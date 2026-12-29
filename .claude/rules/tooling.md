---
paths:
  - "tools/**"
  - "performance/**"
  - "PlanLaunch.md"
---

# Publishing tools, benches, the phone, the old places

- **Badges, passes and bundles:** `tools/badges/publish.py` and `tools/shop/create_bundles.py`, dry runs until `--create`,
  and `--create` only on the user's yes, through `ask-terminal` (the live key's password, `tools/live_key.py`); `tools/shop/update_icons.py [--update]` sets the store pictures from
  `Assets/ui/store/make.py`'s icons; `tools/shop/create_run_products.py [--create --reprice]` the run's products priced
  in `RunProductsCore` (revives, doublings, HEAL ALL, NUKE). `tools/shop/starter_pack.py`: the Starter Pack's
  product (sold five days a player, its old pass off sale). A bundle's new price:
  ShopCore first, then `--reprice <Bundle>`.

- **The benchmark of everything** (`performance/bench/README.md`): `python3 tools/bench/bench.py studio game|lobby <label>
  [--only=word,word] [--fast]` runs every screen, gun, ability, look, trick, enemy, boss move, event, mission and place,
  and both parts of the tutorial, one after another in a playtest, with the MicroProfiler read for each; the console's `bench` runs the same on a
  phone, read by `bench.py phone <label>` (`--catch` records each phase, kept if a frame of 200 ms or more fell in it); `report`, `case` and `compare` read a run. Its cases come from `DataCore`, the
  console's words and every `GamepadController.Screen`'s `Bench` field, so **a new screen gives its `Bench` (how it is
  opened, what else is pressed on it)** and everything else joins by itself; a card only the server sends is a line in `BenchService`'s `SHOWS`. Studio's window must be on show. A change
  that could cost frames is run through its cases before and after.
- **Max graphics is measured too, and the PC beside it** (the user, 2026-12-29: "you've only measured the ones at low graphics", "you should also read how my cpu / gpu / ram / disk is"):
  `bench.py sober <place> <label> --only=<words> --level=10 --gpu=radeon` plays the TEST place in the user's Sober on this PC's weak chip (their screen and account: only on their yes), with
  `tools/bench/pc_load.py` marking every phase something else was busy in. On the phone the level is Roblox's own slider (its menu): a run says `tier 3` at 10; put it back to 1, and leave the game by a link to another place before the app is closed, or Roblox forgets it (killed at once, it kept 10). What a part costs: the
  `turns/` cases (`tools/bench/turns.py <label>`), never two runs of one crowd; the first case after a join is not to be read.
- **An update without the others' unfinished work**: `tools/patch_place.py <place> <published.rbxl> <out.rbxl> <src files>` (scripts only, `tools/rbxl.py`; never lune's `serializePlace`, it loses properties);
  a change to the map is a Luau script run on a copy of the published file in a windowless Studio.
- **Performance benches:** `performance/optimization-2026-11-26/harness/` runs the game's modules in ree (`mounts.sh`
  server code, `runfx.sh` client utils, `Context.StandIn` for a before / after, priced by `Context.WorkSeconds()`). ree
  runs no GC: judge allocation-bound work by `--profile alloc`. The `studio_*_bench.py` ones were written for the
  retired Tripwire daemon: port them to `tools/studio_mcp.py` first. **What a write costs the renderer** (a FastCluster
  rebuild) is counted with `performance/scripts/fastcluster-probe.luau` (its header lists the traps); `performance/17`.
- **On the phone** (the user's Android over USB, any Roblox game, ours or another of the genre): `tools/phone/bench.py
  <s> <label>` (real frame times, clocks, temperatures, threads), `mp.py <label> [frames]` (the MicroProfiler dump
  over USB in seconds), `mpread.py <dump> [--under=TIMER] [--parents=TIMER]` (any dump summed per timer, through
  LibMP), `restart.py [universe] [place ids]` (every server, or those places' alone, onto the latest publish). With the settings' MEGA DEBUG on (staff only), the client prints
  `[perf]` counts to `adb logcat`. `performance/phone/README.md` opens with where the work stands and what is next,
  then the setup and the traps: a frame rounds up to the next refresh, Studio at 240 fps understates per-event work.

- **A place opened by the Studio MCP (`open_place`) has no Rojo**: its plugin waits for a click on Connect. Send it the
  disk's scripts with `python3 tools/studio_sources.py lobby|game|afk [--check] [--save]` (new files too; a module that is
  gone from the disk is deleted by hand there), then publish.
- **`publish_test.py` closes the test universe's servers on older versions**, a phone's run with them: it refuses while a
  bench reads the phone, but for `--under-phone` (the phone is in a place whose version is the newest).
- **What a freeze on the phone was** is told by `tools/phone/threads.py record` beside the run (which threads ran, what
  they waited for): a dump taken for it is a 3 s freeze of its own, and comes too late for a frame of a join.
- **The old places, offline:** `research/OldGame` and `research/OldLobby` (gitignored) dump the user's saved copies
  (`GameOld.rbxl`, `LobbyOld.rbxl` in Vinegar's `Documents/KillAllTheMonsters`: every script as a file, `_tree.txt`,
  `_assets.txt`): grep them instead of reading scripts through the Studio MCP; regenerate with
  `tools/oldplaces/dump.luau`. `research/Review-*.md` review what to port.
- **New clips or sounds before a LIVE publish: `python3 tools/grant_live.py` (what is new), then `--go`** with the Lobby, Game and AFK Studios open. Before a test publish it is `tools/grant_test.py`. One group owning both
  the game and the asset was not enough in the test universe: a refused clip leaves a monster standing still. A grant is permanent; the user's yes for everything the game uses: 2026-12-25.
