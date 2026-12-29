# Phone benches

Measured on the user's Android over USB (`tools/phone/`), started 2026-12-13. Works on any Roblox game, so ours can
be held against others of the genre on the same phone.

## Where it stands (2026-12-13, after round 8) and what is next

**The loop.** I change and check in Studio; the user publishes both places (the Open Cloud key cannot publish);
`tools/phone/restart.py` (Open Cloud `universes/10768635421:restartServers`, the live key: the user types its password) puts the phone on
the new version; the user plays a solo crowd run (`roblox://placeId=105859632802526`, PLAY, SOLO, CREATE: our buttons
need a held press, `adb shell input swipe x y x y 110`); I take `mp.py` dumps at the peak and `bench.py` runs (never
both at once), and with the settings' MEGA DEBUG on (staff only; DEBUG INFO is the readout alone since 2026-12-20), `adb logcat | grep "\[perf\]"` gives the probe's counts (its own
walk costs ~2 ms a frame: off for fps runs). Read a dump with `mpread.py <dump> [top] [--under=TIMER]
[--parents=TIMER]`. Every client per-frame hook has its own MicroProfiler label (`GlobalClient/Utils/frameLabel`;
`HudController`, `WeaponController` and `EnemiesController` also label their parts: `Hud.*`, `Weapon.*`,
`Enemies.*`).

**Done** (each measured on the phone unless said):

| Fix | Before -> after |
| --- | --- |
| SHOP theatre runs only while its case is on screen | lobby client scripts 9.8 -> 6.0 ms |
| Results stage: the shaft rides one welded part | results screen 15-23 -> 31.7 fps |
| Leaderboard champions moved by their root | 42 -> 16 us each a frame (Studio) |
| Enemy arrivals: no Transparency fade below High, 3 steps on High | FastCluster rebuilds 4.5 -> ~1.9 ms a frame |
| UI gestures stepped at the tier's rate (`UiClock.SetRate`: 24/s below High, 60 on High; below High half the frame rate, never under 8) | not yet read on the phone |
| Damage numbers moved at 24/s below High | not yet read on the phone |
| Crowd sound cap (`SoundsCore.SetCrowdVoices`: Low 6, Medium 10) | playing 21-57 -> 10-16; FMOD mixer 6.4 -> 4.3 ms |
| Crowd one-shots on kept voices (`crowdVoice`), not a clone a play | `stepInstances` (Sound) 5-6 -> 0.42 ms |
| REWARD FLIGHTS setting (both places): coin and Gem flights off, currency the same | a player's choice |

**To read on the next phone run** (added 2026-12-17): the studded voxels (four 1024 px sheets every kit shares, the same particle
counts, lights drawn about twice the area) and the Minotaur's painted shapes (up to 51 spikes and 15 cubes for under a second; a
phone on Automatic is Medium, so 60% of the rows). Cast Frenzy in a crowd and read `AbilityController`'s label.

**Next, biggest first** (dump `r8-b`, a wave-15 fight, the script thread `RBX Worker C` holding the frame at 76% of a
core; the GPU sits at its lowest clock, 36-67% busy):
1. **GUI, ~22 ms.** Layout on the script thread, 9 passes a frame (`Layout` 7.7 incl, `UpdateUILayouts` in
   PreRender): each ScreenGui written in a frame is laid out again. Written almost every frame in a fight (Studio
   census): HudItems (NUKE ALL's breathing UIScale; PixelSnap rewrites its borders' thickness with it), EdgeMarks,
   FloatingNumbers (damage numbers), HudGold, HudLive (countdown and skip bar), Crosshair, Vignette. Merge the small
   per-frame ones into one ScreenGui (no change seen), and write each only on change. Drawing on Main:
   `Pass2d/PlayerGui` 6.3, `UI` 3.5, `fillGuiVertices` 3.8, `Process GuiEffect` 110-237 a frame (UIStroke and
   gradients of the gloss look). Touch input walks every GUI layer per touch event (`GuiLayerCollector::
   processDescendants` 80-121 a frame under `ProcessInput`, ~2 ms): fewer enabled ScreenGuis.
2. **Network, ~6-10 ms** (`Script_Network` incl): Blink's decode plus the handlers it calls; inside it
   `Script_TopbarPlus` runs 17-27 times a frame (~1.2 ms): find what pokes the top bar per event; `EdgeMarkController`
   binds its step from a network handler (now labelled).
3. **UI animations** (`Script_UiClock`, 2.3-3 ms) and the **HUD update** (`HudController` 2-4 ms incl, its own groups
   only ~0.7: the rest is vide's batch writing the HUD every frame). Read them again with the 24/s rate live.
4. **Weapon** (`Weapon.effects` 1.4, `Weapon.findAim` 0.8 with AUTO fire), **Enemies** (`EnemiesRender` 0.7-2.2),
   **Coins** (~1-1.7), **TelegraphController** (~1).
5. **FastCluster rebuilds left (~1.9 ms, 0.5-0.7 a frame):** rigs made (a clone parented when a type's parked pool is
   empty) and destroyed (pool full, or a type never reused). Studio counts them with a census on `Workspace.Enemies`
   ChildAdded / ChildRemoved and mesh Transparency changes.
6. ~~SAMM's final bench~~: done (round 9). At the peak we are level on the CPU; the GUI is ~11 ms a frame dearer
   than SAMM's, our scripts ~5 ms cheaper. Our `Simulation` is 3.3 ms dearer: look at the PreSimulation hooks.

**Learned on the way** (each cost a wrong turn first):
- Studio runs at 240 fps: per-event work (hits, kills, network) is spread over 16x the frames a 15 fps phone has, so
  Studio's ms a frame understates it; compare per second.
- The phone is held by the CPU (the script thread), not the GPU, in our fights.
- `Sound/stepInstances` did not follow the sounds playing, nor Sounds with an id but unloaded (the phone's lobby: 2,467
  ids, 98 loaded, 0.04 ms): it followed fresh clones played at once (4.3 new channels a frame).
- Every Transparency write on a skinned rig rebuilds its home's FastCluster (performance/06, 17), fades included.
- Rojo misses `sed -i` (it replaces the file): write in place, or stylua the file after.
- Reading a LibMP capture in Studio freezes the client for a moment: run it in a `task.spawn` and read a StringValue
  after; ScriptProfilerService (PluginSecurity) works from the MCP's `execute_luau` on the Server
  (`script-profile.luau`).

## The tools

| Command | What it gives |
| --- | --- |
| `python3 tools/phone/bench.py <s> <label> [--place ID]` | Frame times of whatever Roblox draws (SurfaceFlinger's gaps between presented frames: fps, p50-p99, share over 20 / 34 / 50 ms, hitches), every 5 s with temperatures, CPU and GPU clocks, GPU load, memory and Roblox's busiest threads. Saved as JSON in `runs/` |
| `python3 tools/phone/session.py <label> [--every S]` | A whole game, until stopped or Roblox closes: `bench.py`'s windows end to end with a shot and a dump every minute between them, the client's log beside. Saved as it goes in `runs/<date>-<label>/` |
| `python3 tools/phone/mp.py <label> [frames]` | The phone's MicroProfiler dump over USB (adb forwards port 1338), no browser or Wi-Fi: 30 frames in 3 s, 120 in 9 s. Saved in `mp/` (not in git) |
| `performance/phone/script-profile.luau` (Studio MCP `execute_luau` on the Server, in a playtest) | The client's Luau by callback and function, ms a frame (ScriptProfilerService). The MicroProfiler calls all our client code `Script_Client`; this names the module and line |
| `python3 tools/phone/restart.py` / `fetch_place.py <placeId> <dir>` | Restart every server on the latest publish (`<universe> <place ids>`: those places' alone); download a place's saved version and dump its scripts (what a publish ships) |
| `python3 tools/phone/mpread.py <dump> [top]` | A dump summed per thread and timer by self and inclusive time, the table `ingame-2026-12-12/harness/profile.client.luau` prints from Studio. Reads phone, desktop or Studio dumps offline through Roblox's LibMP (`tools/phone/setup.sh` once) |

Setup once: `android-tools` installed, USB debugging on and this computer allowed on the phone, then
`tools/phone/setup.sh`. The phone's USB mode can stay on "charging only". The MicroProfiler must be on in Roblox's
in-game settings for `mp.py`.

## Traps

- **A frame is rounded up to the screen's next refresh.** At 60 Hz a 49 ms frame shows as 66.7 ms: a flat 15 fps
  with every frame 66 ms is real work landing in the fourth refresh, not a cap. Read the dump before calling it one.
- **A script's MicroProfiler label is the script whose thread started the work**, not the module that holds it. A
  callback run by `LoadingGate.MarkLifted()` runs on the loading screen's thread, so whatever it binds or connects
  shows as `Script_LoadingScreen` for the rest of the session (the lobby's results stage, below).
- **The phone throttles on skin temperature** (the A13 from 36 C; it sat at 33-35 C at rest). Start runs to compare
  cool, and read each window's clocks before blaming a game.
- **The phone runs a blue-light filter app** (`com.eyefilter.nightmode`): a see-through layer over every app, which
  the phone blends each frame and screenshots show as a brown tint. It costs every game the same; turn it off for a
  clean number.
- Roblox on this phone runs at graphics Quality 1 (manual) and draws 720 x 1605 for a 1080 x 2408 screen (the dump's
  header). A comparison with another game holds only at the same level.
- `--place` joins a public server on the phone's account. The Roblox home screen draws 1 fps: a run with no game up
  reads 1000 ms frames.

## The phone

Samsung Galaxy A13 (SM-A135M), Android 14, Exynos 850 (8 x Cortex-A55, 2.0 GHz), Mali-G52 (377-1001 MHz), 60 Hz.
Roblox's busiest thread is `RBX Worker C` (scripts, PreRender, Heartbeat); `RBX Main` presents.

## First results, 2026-12-13: the lobby's results stage

The lobby after a match, results stage up (the player did not press LOBBY): **15.1 fps, every frame 66 ms**, GPU 30-46%
busy, CPU clocks at about half. Not a cap: the 118-frame dump (`mpread.py`) shows the script thread busy 45-49 ms of
each frame:

| Timer (thread) | ms a frame |
| --- | --- |
| `Script_LoadingScreen` (Worker C): the results stage's `stepStage`, bound to the render step from `LoadingGate.OnLifted` | 21.9 |
| `Script_Client` (Worker C): every other client script | 8.5 |
| `queryOcclusion` (Workers A, B, C) | 12.4 |
| `SceneUpdater::updateInstancedClusters2` (Main) | 4.5 |
| `acquireFramebuffer` (Main): waiting for the next buffer | 26.3 |

`LobbyEnteringController`'s `stepStage` (`Stage.Step` in a `vide.batch` each frame) is the biggest single cost the
phone has in the lobby. Not yet looked into or changed. A run with the stage closed is still to take.

## Round 1, 2026-12-13: against Survive a Million Monkeys

Same phone, Quality 1, the skin 35-42 C through the runs (it throttles from 36: read each run's windows).

| Run | fps | p50 / p95 ms | Where the time goes |
| --- | --- | --- | --- |
| SAMM lobby (universe 10673920146, place 99409088950210) | 18.4 | 50 / 118 | GPU 60-100% busy |
| SAMM match, waves 1-4, a teammate fighting | 31.4 | 33 / 50 | CPU 24 ms a frame, its scripts ~4 ms (`Script_Bootstrap`); GPU 56-81% |
| Ours, lobby, results stage closed (live before round 1) | 28.7 | 33 / 66 | CPU 39 ms a frame; **our client scripts 9.8 ms**, GUI 8 ms |
| Ours, results stage up (live before round 1) | 15-23 | 66 / 66 | the stage 22 ms a frame |
| Ours, match wave 1 (solo, about 20 s seen) | 34-41 | 33 / 50 | GPU 80% |

What the lobby's 9.8 ms was (Studio, `script-profile.luau`, PC ms a frame; the phone runs Luau about 8-10x slower):

| Cost | Studio before | After round 1 |
| --- | --- | --- |
| `TheatreController` step: the SHOP's case show and hologram ran with the case behind the camera (the spawn faces away from it, 39 studs off) | 1.03 | 0.015 (runs only while the case is in view, 1.5 s grace) |
| Results stage (`LobbyEnteringController.stepStage`): `PivotTo` of the 381-part shaft every frame | 2.8 | 0.72 (the shaft rides one anchored part on welds) |
| Leaderboard champions: `PivotTo` of three dressed avatars a frame | 0.16 | about 0.06 (their anchored root moved alone: 16 us against 42) |

Found on the way: on this phone the match's loading screen takes most of wave 1, and a solo player who stands still dies
22 s into the run having barely seen it.

## Round 2, 2026-12-13: round 1 live, both games under a crowd

The user played each solo, letting the crowd build. In-fight windows only:

| Run | fps (15 s windows) | Mean | Phone |
| --- | --- | --- | --- |
| Ours (wave 1-16, treasure hunt) | 18.4 18.5 18.1 13.8 17.3 13.4 16.6 20.8 18.2 18.6 15.6 | ~17 | thermal status 1-2 |
| SAMM (solo) | 33.9 28.0 30.3 24.3 22.1 18.3 16.6 23.8 | ~25 | status 2-3 (hotter) |
| Ours, results stage, after round 1 | 31.7 | | was 15-23 |
| Ours, lobby at spawn, after round 1 | 27.8 | | client scripts 9.8 -> 6.0 ms; now held by the GUI and transparency on Main |

Our fight on the phone (dump `katm-run-crowd2`, mean CPU frame 64 ms): `Script_Client` 11 ms self (13.6 with what it
calls), `Script_UiClock` 2.4, `EnemiesRender` 1.7, GUI on the script thread (GuiLayerCollector, Layout, Post-Layout)
about 7 ms, GUI on Main (Pass2d/PlayerGui, UI, fillGuiVertices) about 10 ms, `FastCluster::updateGeometry` 2.8 ms (a
rebuild every 2-3 frames), touch input 6.7 ms (`GuiLayerCollector::processDescendants` 121 times a frame under
`ProcessInput`). Studio with 225 enemies and firing puts our client at 4.1 ms, enemies 2.15 of it: the phone's 11 ms
does not scale from Studio, so every client per-frame hook now has its own label (`GlobalClient/Utils/frameLabel`,
`HudController` by hand) and the next phone dump names them. `mpread.py --under=TIMER` lists what runs inside one.

## Round 3, 2026-12-13: the labels on the phone

Two dumps of one solo run (wave ~10, then wave 18 with a crowd and the Gold Enemy): CPU frames 76 and 97 ms
(13 and 10 fps). The script thread, by label (ms a frame, the second dump):

| What | ms |
| --- | --- |
| GUI layout (`UpdateUILayouts` in PreRender: 9 `Layout` passes a frame, one a ScreenGui written; `Post-Layout Event Dispatch` 3.2) | ~14 |
| `Script_Network` (Blink's decode and the handlers it calls; `EdgeMarkController` binds its step from one) | 9.5 |
| `EnemiesController` (6.1 with `EnemiesRender` 3.2) | 6.1 |
| `stepInstances` under `Sound` (the engine's per-frame sound step) | 4.8 |
| `HudController` (its ~25 sub-updates a frame) | 4.4 |
| `WeaponController` | 4.2 |
| `Script_UiClock` (every UI animation) | 3.0 |
| `TelegraphController` | 1.8 |

Our lobby runs 0.8 layout passes a frame and SAMM's fight 0.6; `stepInstances` is 0.04 ms in our lobby and 0.13 in
SAMM's fight. In Studio the sound step does not grow with idle loaded sounds (2,000 added: 0.011 -> 0.008 ms), nor with
sounds played and stopped, and 100 playing cost 0.05 ms: the phone's 4.8 ms is not explained yet, so the debug readout
now prints counts (below).

**Probe**: with the settings' MEGA DEBUG on, the client prints `[perf] fps sounds loaded playing looped guis objects |
playing names` every 5 s, which on the phone reaches `adb logcat` (FLog::Output). `mpread.py --parents=TIMER` says
which timers a timer ran under (who forced a Layout). Studio at 240 fps spreads per-event work over 16x the frames a
phone at 15 has: compare event-driven costs per second, not per frame.

## Round 4, 2026-12-13: wave 20, 101 enemies, with the probe

Dump `probe-b`: CPU frames 100 ms (10 fps). By what (ms a frame, all threads that hold the frame):

| What | ms |
| --- | --- |
| GUI: layout on the script thread (9.5 passes, `Layout` 9.9 incl) + drawing on Main (`Pass2d/PlayerGui` 7.0, `UI` 3.4, `fillGuiVertices` 4.0) | ~24 |
| `Script_Network` incl (its own 4.2; `Script_TopbarPlus` 1.2 from 27 calls a frame; `EdgeMarkController` 0.45) | 10.1 |
| `EnemiesController` incl (`EnemiesRender` 2.2, `Enemies.blends` 0.3, `Enemies.rigs` 0.15) | 6.0 |
| `stepInstances` (Sound) | 5.7 |
| `FastCluster::updateGeometry` (Main, a rebuild most frames) | 4.5 |
| `HudController` incl (its groups 0.66: the rest is vide's batch writing the HUD) | 3.9 |
| `WeaponController` incl (`Weapon.effects` 1.4, `Weapon.findAim` 0.8) | 3.1 |
| `Script_UiClock` | 2.9 |
| `CoinsController` | 1.7 |

The probe on the phone: 9-45 sounds playing, 60-460 loaded of ~2,700, the total moving every 5 s (Sounds made and
let go). The probe's own walk costs ~2.6 ms a frame while DEBUG INFO is on (`DebugInfoController`): read the other
labels with that in mind, and keep it off for fps runs. It now also counts Sounds with an id (`ids`), to test whether
the sound step follows Sounds woken but not loaded.

## Round 5, 2026-12-13: first fixes from the labels

- **Enemy arrivals rebuilt the crowd's FastCluster every frame.** A spawn faded in by writing its mesh's
  `Transparency` each frame for 0.5 s, and every such write rebuilds its home's cluster (performance/06, 17): the phone
  rebuilt a cluster 0.7 times a frame in a fight (4.5 ms). Below High a body now drops in solid (no write); on High
  the fade is 3 steps. Studio (High), firing into a full crowd: 1.9 Transparency writes a second.
- **UI gestures stepped at 24 a second below High, 60 on High** (`UiClock.SetRate`, set by
  `GraphicsQualityController`), as Ballarc steps its floating numbers; damage numbers too below High. A phone already
  under 24 fps in a crowd gains nothing from it; the lobby, early waves and better phones do.
- **COIN AND GEM FLIGHTS** setting (the match's settings, INTERFACE): off, no coin or Gem is thrown or heard in the
  world; the currency is credited as before (the server pays first, the coins are pictures).

## Round 6, 2026-12-13: round 5 on the phone (the sound step's cause here was wrong: see round 7)

Dump `r6-a` (wave ~15 fight, probe on): `FastCluster::updateGeometry` 1.76 ms at 0.3 a frame, down from 4.5 at 0.7
(the arrival fade). Bench 10.6 fps over 60 s of a heavy wave; GPU 34-55% busy at its lowest clock (361-397 MHz),
`RBX Worker C` 75%: the phone is held by the CPU, the script thread, not the GPU.

The probe: ~970-1,000 Sounds with an id, 94-253 loaded (Studio: every one with an id is loaded). Not the cost: 1,000
Sounds whose id cannot load raised Studio's `stepInstances` 0.006 -> 0.013 ms. What it follows is the sounds playing:
our lobby (~2 playing) 0.04 ms, the pod's pause (9-20) 3.2, a fight (21-57) 5.7-5.9; about 0.13 ms a frame per sound
playing on this phone (Studio: 100 playing, 0.05 ms). SAMM's fight: 0.13 ms in all. So below High the Crowd bus (coins,
casings, debris, hits, deaths, steps) is held to `CROWD_VOICES` at once (Low 6, Medium 10;
`SoundsCore.SetCrowdVoices`); Focus, UI and music always play. Seen in Studio with High set to 4 for the test.

The UI's step rate now also follows the frame rate below High: half of it, never under 8 a second (60 fps: 24; 30: 15;
20: 10; 15 and 10: 8), simulated in lune. Rojo misses a `sed -i` (it replaces the file): write files in place.

## Round 7, 2026-12-13: the sound step is not the playing count, nor unloaded ids

Run `katm-run-r7` (150 s, waves ~10-15): 16.6 fps. Playing at once 10-16 (the Crowd cap held: 21-57 before), yet
`stepInstances` stayed 5.1 ms (`r7-a`). The lobby on the phone: 2,467 Sounds with an id, 98 loaded, `stepInstances`
0.043 ms (`lobby-r7`), so unloaded ids cost nothing either. Studio mid-wave: 0.034 ms, flat with 1,000 idle or played
voices added in SoundService. What the phone's match has that its lobby and Studio do not: 4.3 new FMOD channels a frame
(SAMM ~0), `FMOD nonblocking thread` 44-60% of a core, and every Crowd one-shot a fresh clone of a Sound whose audio the
phone has let go. Roblox's tag table: `Sound/stepInstances` "updates the volume of active sounds in the workspace".

Change: a non-looping Crowd clip's one-shots play on up to 3 kept voices per clip (`SoundsCore` `crowdVoice`), placed
again for each play, not a clone and an Attachment made and destroyed each time. Studio: 63 voices after a fight, no
errors. To read on the phone: `stepInstances`, `createFMODChannel_`, the nonblocking thread.

## Round 8, 2026-12-13: kept Crowd voices on the phone

`r8-b` (a fight, skin 40-41 C, throttling): `stepInstances` **0.42 ms** (5.1-5.9 in r6/r7), `createFMODChannel_` 2.5 a
frame, FMOD mixer 4.3 (5.5-6.4). `r8-a`, earlier in the run, 3.3 ms: likely a burst of new voices being made. Bench
14.2 fps over 90 s, hot. `bench.py` crashed when a Roblox thread ended mid-read (cat failed): the read now tolerates it.

What leads now on the script thread (`r8-b`): GUI layout (`Layout` 7.7 incl, 9 passes), `Script_Network` 5.9 incl,
`Script_UiClock` 2.3, HUD ~2.9; on Main the GUI's drawing (`Pass2d/PlayerGui` 6.3, `UI` 3.5, `fillGuiVertices` 3.8).

## Round 9, 2026-12-13: SAMM's final bench, a big crowd

The user played SAMM solo up to wave ~14 with a big crowd (well over 100 monkeys on screen), the phone hot (skin
38-41 C, as in r8). Benches: early waves 30-32 fps; the peak 16.2 fps over 30 s (p50 66 ms), the GPU at 99% and its
top clock (699 MHz) for the first time in any run. Dump `samm-peak-a` at the peak against ours `r8-b` (a wave-15
fight, as hot), ms a frame:

| What | SAMM peak | Ours r8-b |
| --- | --- | --- |
| CPU frame (mean) | 74.8 | 73.1 |
| Game scripts (SAMM `Script_Bootstrap`; ours `Script_Client` + `Network` + `UiClock` + `TopbarPlus`) | 31.4 | ~26 |
| GUI layout (`UpdateUILayouts` incl; `Layout` passes) | 3.2 (9.1) | 8.2 (9.2) |
| GUI drawing on Main (`Pass2d/PlayerGui` + `UI` + `fillGuiVertices`) | 6.1 | 12.4 |
| `Process GuiEffect` calls a frame | 10 | 149 |
| Touch (`ProcessInput` incl) | 5.7 | 5.9 |
| `Simulation` incl | 8.8 | 12.1 |
| `FastCluster::updateGeometry` | 3.2 | 1.9 |
| FMOD mixer / `stepInstances` | 4.4 / 0.41 | 4.3 / 0.43 |

At the peak we are now level with SAMM on the CPU, with a different split: our scripts cost ~5 ms less, our GUI
~11 ms more (layout +5: SAMM lays out as many passes, each far cheaper; drawing +6, with 15x the GuiEffects, the
gloss look's UIStrokes and gradients). The GUI is what stands between us and beating it. Also to look at: our
`Simulation` (+3.3; PreSimulation hooks run in it). Right after the peak (`samm-peak-b`) SAMM was held by the GPU
(`Present` 22.7 ms), which ours never is.

## Round 10, 2026-12-13: the HUD census, far bodies, a baked gloss look

**Far bodies.** A phone drew enemies to `TOUCH_RENDER_DISTANCE` (150) times the graphics scale: 60 studs at level 1,
the user's phone, while SAMM's swarm is seen far off. Now every device draws them to at least `MIN_RENDER_DISTANCE`
(250), 400 on Automatic (`EnemiesController`); a far body is held still between packets and our fights leave the
phone's GPU idle. To read on the phone.

**HUD census** (Studio, wave 18, 240 bodies, 480 frames): 21 ScreenGuis enabled, 738 GUI objects shown, 186 UIStrokes,
77 UIGradients, 239 UICorners. Written most frames: `HudItems` (every frame: NUKE ALL's breath, its UIScale twice
and PixelSnap's border thickness with it, 42 objects), `HudLive` (330 of 480: the SKIP WAVE fill, the wave plate's
flash, an event panel's bar; 69-229 objects). One gloss card (NUKE ALL) is ~40 objects: two faces, a glass pane, four
strokes, six gradients, eight bracket frames; SKIP WAVE is 34, the own health bar 79.

Change: the HUD's breath (`state.Breath`) and the SKIP WAVE fill were written by HudController's every-frame update,
outside the UI rate: they now write only on frames `UiClock.HasStepped()` (24 a second below High, 8-12 at a phone's
crowd frame rate). Seen in Studio with the rate forced to 24.

**Baking the gloss look** (`tools/uibake/bake.py`, images in `Assets/ui/baked/`): the look changes only top to
bottom, so a piece rendered (rur, transparent canvas, 4 px a design px) at its own height is exact at any width as a
9-slice with a stretching middle column, and a 9-slice's corners scale with a UIScale as the live look's do (Studio,
2026-12-13). Against the live parts: mean difference 0.5/255 at desktop 1x, 0.2 at 2x; at phone density 1.6 (3.6% of
pixels off by more than 8), the live look's PixelSnap'd 1 px rim against the baked one's softer edge.

Then wired, the way BeACastleLord draws its panels: one 9-slice per look, never per height (a first try keyed by height
came to 481 pictures; without it, 103 looks). 123 looks on one 1024 page (`UI/BakedLooks`, UI.md "Baked faces").
Studio fight at wave 22: 738 -> 584 GUI objects shown, UIStrokes 186 -> 117, UIGradients 77 -> 43, UICorners 239 ->
169; the lobby builds 453 baked faces. To read on the phone. The brackets were baked too and put back: their 1.5 px
line drew fainter as a picture than as a stroke (UI.md, "Baked faces"); they stay live (12 objects a set).

## Round 11, 2026-12-13: baked faces, the far swarm and the UI rate on the phone

The user played a solo crowd run (wave 13, a big crowd; skin 37 C, cooler than r8's 40-41). Dumps `r11-peak-a` (at the
user's "now") and `r11-peak-b` (the crowd bigger), against `r8-b` (wave 15), ms a frame:

| What | r8-b | r11-peak-a | r11-peak-b |
| --- | --- | --- | --- |
| CPU frame (mean) | 73.1 | 57.3 | 71.2 |
| `UpdateUILayouts` incl (`Layout` passes a frame) | 8.2 (9.2) | 3.4 (3.2) | 5.3 (5.6) |
| `Pass2d/PlayerGui` + `UI` + `fillGuiVertices` (Main) | 12.4 | 9.5 | 10.1 |
| `ProcessInput` (touch) | 5.9 | 4.4 | 6.0 |
| `Process GuiEffect` calls | 149 | 105 | |
| `Script_Network` incl | 5.9 | 1.4 | 4.5 |
| `Script_UiClock` / `HudController` | 2.3 / 2.9 | 1.4 / 1.2 | 1.7 / 1.9 |
| `EnemiesRender` | 0.7-2.2 | 2.5 | 3.6 |
| `Simulation` incl | 12.1 | 12.4 | 15.8 |
| `stepInstances` (Sound) | 0.42 | 2.2 | 1.7 |
| `FastCluster::updateGeometry` | 1.9 | 0.5 | 0.4 |

Benches: 12.1 fps over 30 s at the peak, 15.9 over the next 40 s (r8: 14.2 over 90 s, hotter). The GUI is 5-9 ms a
frame cheaper (layout passes 9 -> 3-6, the HUD's draw down a quarter); the far swarm costs on the script thread
(`EnemiesRender` up 1.5-3 ms: more bodies placed each packet), the GPU still idle (60% at its lowest clock). The
script thread moved to `RBX Worker B` this session. Open: the sound step back to 1.7-2.2 ms (the kept voices held it at
0.42 in r8: find what makes fresh clones again), 255 `IkControlManager::update` a frame, the physics step.

## Round 12, 2026-12-13: after round 11

- **Far bodies stepped one frame in three** (`EnemiesController` `FAR_STRIDE`): a body shown and held still past the
  clip distance (not animated, not driven, no flinch or arrival under way) is stepped on its own turn by id. It only
  hops when a packet lands, so a frame or two late at that distance is not seen. Studio: 254 rigs placed, no errors.
  To read on the phone (`EnemiesRender` was 2.5-3.6 ms in r11).
- **The sound step's 2 ms in r11 is not reproduced on a PC**: a Studio fight at wave 13 with AUTO fire made ~4 Sounds
  a second (most the Crusher's beeps), none inside the rigs, 13 playing, 40 kept voices. The DEBUG INFO probe now adds
  `made <n>: <names>` to each `[perf]` line (Sounds made in the world since the last line): read it on the phone.
- **The physics step (`Simulation`, 12-16 ms) is mostly not physics**: our enemy step runs in it (~5 ms, most of it
  `EnemiesRender`), the engine's world step 3.7 ms (14 substeps a frame at 240 Hz for the player's own Humanoid at
  ~16 fps), the skinned bones and joints ~2 ms (`updateBones`, `applyJointTransforms`). The 255
  `IkControlManager::update` a frame are the engine's per-Animator step on the rigs (0.3 ms); no IKControl of ours.
- **Brackets baked per screen scale: no.** rur at the phone's density: a picture baked at exactly that scale holds the
  1.5 px line as one crisp pixel at its coverage (216/255 for 0.85 px), where a live stroke is never under one whole
  pixel at full strength; and drawing 1:1 needs the picture's scale to be the HUD's, which follows the screen height
  and the device. The brackets stay live.

## Round 13, 2026-12-13: round 12 on the phone (DEBUG INFO on)

Benches: 19.7 fps over 40 s (a Boulder Run, a crowd), 15.0 over the next 40 (the T-Rex's wave and the pod). Dumps
`r12-a` (the crowd) and `r12-b` (the boss wave), ms a frame:

| What | r11-peak-a / b | r12-a | r12-b |
| --- | --- | --- | --- |
| CPU frame (mean) | 57.3 / 71.2 | 65.8 | 68.9 |
| `EnemiesRender` (`FAR_STRIDE`) | 2.5 / 3.6 | **1.1** | 2.6 (a boss: always stepped) |
| `stepInstances` (Sound) | 2.2 / 1.7 | 1.6 | 0.24 |
| `UpdateUILayouts` (`Layout` passes) | 3.4 / 5.3 (3-6) | 6.9 (7.7) | 5.4 (6.1) |
| `HudController` | 1.2 / 1.9 | 2.7 | 3.4 |

The probe's `made`: 0-34 Sounds a 5 s (most the kept voices' first plays, HoverHud, the countdown), so fresh clones
are no longer the sound step. It follows the audio loading instead: while the fight ran, 124-221 of ~880 ids stayed
loaded, going down as well as up (the engine letting audio go: our dormant ids are only ever filled in), with `FMOD
nonblocking` at 60% of a core and `stepInstances` 1.6 ms; once settled at ~700 loaded, 21% and 0.24 ms. The layout
passes and the HUD's own step rose with an event panel up (the Boulder Run's) and the boss wave: read the event
panels' writes next.

## Round 14, 2026-12-13: the UI rate never reached the HUD

The event panels' census (Studio, a Boulder Run, the UI rate forced to 24 a second) found the HUD written on 75-98% of
frames. 77 modules require `UiClock` by `StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock`, but
`GraphicsQualityController` (and `lookPaint`) by `script.Parent.Parent.UI.UiClock`: at run time two copies of the
module, each with its own rate. The phone's 24 a second was set on a copy only the controller used, so since round 5
every HUD and screen gesture on the phone stepped every frame, and round 10's `HasStepped` gates did nothing there.
Both now require the UI's copy.

The HUD's update (`HudController` `updateFrame`) now also runs only on the UI's steps, with the time between them
(capped at 0.25 s): it wrote the Gold slab's light and count, the boss bar's segments, the countdown's beat and the
event panels' sync every frame of a fight, and nothing in it follows the world. The round-10 gates inside it went.

Studio, the rate forced to 24 at ~236 fps (10% of frames): `HudLive` written 475 -> 88 frames of 480, `HudGold`
421 -> 36, `HudItems` 181 -> 67, `HudUltimate` 119 -> 4; no errors. Left: `EdgeMarks` every frame (its pointer is
projected each frame, a small ScreenGui). To read on the phone.

## Round 15, 2026-12-20: a whole solo game, recorded end to end

`tools/phone/session.py` (new): 5 s windows from the results stage through the lobby, a Fossil Dig run (HUD wave 13, 4:35)
and back, a shot and a 30-frame dump a minute between windows (`runs/2026-12-20_203802-whole-game/`, dumps
`mp/2026-12-20_20*-whole-game-*`). The published version; skin 40.6 C at the start, 41.9-43.7 C in the fight (hotter than any
round before), yet the CPU's clocks averaged ~1.9 GHz of 2.0 and the GPU 378 MHz at 46% busy: held by the CPU.

| Phase | fps | p50 / p95 ms | Frames over 50 ms |
| --- | --- | --- | --- |
| Results stage before | 32.6 | 33 / 50 | 2% |
| Leaving it for the lobby (27 s) | 16.4 | 50 / 102 | 47% |
| The fight (4.5 min) | 16.7 | 50 / 102 | 48% |
| Its worst 40 s (wave 8, a crowd) | 11.1 | 86 / 134 | 96% |
| Results stage after, just loaded | 17.4 | 50 / 118 | 36% |

ms a frame, against r11's two peaks (other waves and events, a cooler phone: read the size of a gap, not its decimals):

| What | r11-peak-a / b | 211 s, start | 276 s, wave 8 | 343 s, Boulder Run | 403 s, wave 10 | 468 s, wave 13 |
| --- | --- | --- | --- | --- | --- | --- |
| CPU frame (mean) | 57.3 / 71.2 | 45.5 | 92.2 | 73.8 | 46.3 | 43.5 |
| GUI drawing on Main (`Pass2d/PlayerGui` + `UI` + `fillGuiVertices`) | 9.5 / 10.1 | 14.3 | 20.7 | 19.3 | 15.4 | 16.3 |
| `Process GuiEffect` calls | 105 / - | 674 | 779 | 766 | 759 | 862 |
| `UpdateUILayouts` (`Layout` passes) | 3.4 / 5.3 (3-6) | (2.5) | 12.5 (7.9) | 11.0 (6.8) | 3.8 (3.4) | (1.5) |
| `stepInstances` (Sound) | 2.2 / 1.7 | 2.2 | 4.6 | 3.1 | **0.2** | 2.7 |
| `WarmAssetsHear` running | - | yes | yes | yes | **no** | yes |

- **The GUI is dearer again: 7x the GuiEffects.** 105 a frame in r11, 196-231 in the bench match of 2026-12-20 02:00,
  674-862 now. The lettered words (`UI/Lettered`, `LetterRows`, `WorldWords`: strokes and gradients on every word) came in
  between: the suspect here, proven in round 16.
- **The sound step follows our own fetching** (open since r11): 2.2-4.6 ms in the four fight dumps where `warmAssets`'
  `stepHear` runs (itself ~1 ms), 0.2 in the one where it does not; `FMOD nonblocking` averaged 47% of a core over the
  fight. It comes in bursts, not all run: ~2 min at the start, then 20-40 s after each countdown (round 16).
- One dump each: `FastCluster::updateGeometry` 6.8 and `Enemies.rigs` 2.5 at wave 8.
- Memory 825 -> 1031 MB over the fight.

## Round 16, 2026-12-20: round 15's two causes, found in Studio and changed (not yet read on the phone)

- **A UIGradient on text costs one GuiEffect a letter, two with a UIStroke on the label.** Studio, 40 labels of 10
  letters: plain 57 effects a frame, stroke 57, gradient 457, both 857 (`fillGuiVertices` 0.11, 0.19, 0.20, 0.31 ms). The
  HUD on show at wave 8 drew 815, the phone's 674-862; text gradients off 157, text strokes off 462, every other stroke or
  gradient off ~815. (With the HUD hidden by a pod's scene it reads ~90: look at the screen before a census.)
- `Lettered.Words`' block had a gradient of one colour: now its TextColor3. Studio, the old gradients put back and taken
  off in turn, six pairs: 833 -> 502 effects, `fillGuiVertices` 0.65 -> 0.55 ms (noisy). Same picture but the block's
  outline, which the gradient had darkened from the ink to near black (at most 16 of 255).
- Left: the faces' own two-tone gradient, the rest of the count. Dropping it below High would be a change of look.
- **The sounds.** Studio keeps all 1,163 a run holds loaded (1,100 ids, 1,654 s: Music 346, Enemies 305, the Stall 241,
  the T-Rex 145), so no id is broken and Refresh there fetches nothing. The phone has held ~700 at best (r13), so each
  countdown's Refresh fetched hundreds again, 2 started a frame and 6 at a time on Low, each likely pushing another out.
  Refresh now leaves out the place's and the Sets' sounds (the Stall's lost ones come again as each rest opens), and what
  comes next goes ahead of them in the queue: the held gun's and the boss's waited behind the place's, ~2 min on the
  phone. The cost: a shared cue the phone let go of starts late once.
- To read on the phone: `FMOD nonblocking`, `WarmAssetsHear` and `stepInstances` past the first two minutes;
  `Process GuiEffect` (~500 expected). Next if the start's load still hurts: fetch the Stall's 132 sounds before the
  first rest, not at the run's start.
