---
paths:
  - "src/**/*.luau"
  - "tools/lune/**"
  - "Balance.md"
  - "MainConfig.json"
---

# Headless checks: which to run after changing what

- **Headless checks** (`lune run <file> "$PWD"`): `tools/lune/compile.luau src` (the 200-local limit Selene cannot see);
  `tools/lune/sim.luau` (rounds, nav graph and flowfields on a synthetic map, 255 enemies through the real
  `enemiesUpdate`, the packer, the warnings' footprints; it loads the Shared Cores with no engine, so a Core that makes
  an engine object at load, `RaycastParams.new()`, breaks it: make it on first use); `tools/lune/ragdoll.luau`,
  `coins.luau`; `tools/lune/guns.luau` after changing a ladder gun (no paid gun may fall under its tier's free one into
  a boss), `one_gun.luau "<Gun>" [Field=a/b ...]` to tune one in seconds, `early.luau` (a last-tier gun runs over waves 1 to 3: a
  pad sells one on wave 1); `economy.luau` after changing anything that pays or costs Gems (Balance.md section 18); `relics.luau` after changing a
  relic (19); `aim.luau "<Gun>"` after changing how a shot
  is aimed; `siege.luau` after changing the Crystal Siege's rush, health or layout (Balance.md section 9);
  `tutorial.luau "$PWD" <map.rbxm>` after changing `TutorialService`, its `Field` or `RexSpot`, or `TutorialCore` (eighteen kinds of player on the
  real map, pulled with `tools/maps/pull.py`: no beat may hang, overstay or leave nothing near);
  `levels.luau` after changing what a weapon's or ability's level costs (Gems, and shards for the last two) or who takes it;
  `blackmarket.luau` after changing a weapon's price, rarity or gate, a shard drop or `BlackMarketCore` (Balance.md
  section 16); `lair.luau` after changing when the market's queen plays what (`BlackMarketController/Lair`); `run.luau [players] [last wave]` after changing `RoundCore`, enemy or boss health, a starter gun or
  `GunsCore.LADDER_PRICES`, the boss's way, the pod's or the events' timing (`PACE`, `SKIP=1` set how fast the player
  is: bosses, pods and events come by time too), and with `TIME=0 ... none <Class> <level> <pro|normal|noob>` after
  changing an ability (Balance.md section 15); `purchases.luau` after changing what `gift everything` gives, a product's handler, a gift's path or how the profile is saved (crashes and
  outages on the real services); `analytics.luau` after changing a funnel or a write that moves Gems or shards;
  `switches.luau` after adding anything that gives something out; `trials.luau` after changing a free trial (`TrialsCore`, `freeTrials`); `luck.luau` after changing what DOUBLE LUCK or DOUBLE SHARDS does or a prize's odds; `unlocks.luau` after changing what opens a difficulty or how a wave is cleared; `story.luau` after changing what opens a mission, its level or its price; `bundles.luau` after changing a class bundle's contents
  or words; `achievements.luau` after changing an achievement or what it counts; `index.luau` after changing what is on a page of the index, what a discovery pays or a map's bosses (`pace`: what it pays by day); `stall.luau` after moving a piece of the trader's stall, its reach or a potion's recipe; `rain.luau "$PWD" <built map>` after changing when or where the meteor shower's meteors, or the cave's crystals, land (hits a shower, by how the player moves); `rockcut.luau "$PWD" <built map.rbxm>` after changing a rock-roofed map's roof or `Client/Utils/rockCut` (the holes cut at run time leave no rock in them and lose none round them); `squad.luau` after changing `squadShare`, what a kill or a boss pays, or the friends' boost (about 4 min); `megadrill.luau` after changing the drill mission; `trexmission.luau` after changing Kill the T-Rex, `MissionsService`, `RoundCore.GetBoss` or a mission's `Bosses`; `bravomission.luau "$PWD" <the dig's map, tools/maps/pull.py>` after changing Rescue Bravo, its troopers or `breakerTune`; `rootcrystals.luau "$PWD" <built map.rbxm>` after changing where the cave's giant crystals burst out or the pits they leave; `bossfight.luau "$PWD" check` after changing `BossService`, `crystalRex`, `redQueen` or their numbers (`check queen <1..5>` the Red Queen's order of events; `MAP=<built map> ... check lanes` after changing the cave: where she can swing), and with a boss's name (players, fights, skill) for how long a boss lasts and the blows it lands (beside `boss.luau`, which measures each move's dodge); `storyscenes.luau` after changing when a mission's story scene plays or what waits for it (`StoryScenesService`, `BossIntroService`, `CutsceneService`, the arrival, `EnemiesService`'s kill), with `storyscenes_client.luau` (what `StoryScenesController` puts round one) and `storyscenes_landing.luau` (`PodController`'s black after an opening); `goober.luau` after changing the Mini GOOBER's trick (`Service`); `versiontricks.luau` after changing the Crystal Heart's (`CrystalPull`) or the Egg Sac's (`Hatch`); `versiondrops.luau` after changing what a boss drops or `EquipmentDropsService`; `toyseats.luau` after changing the Collector Aura's seats or a worn piece's shape (about 6 min; `Assets/effects/index_aura/worn_shapes.py` first for a piece); `comeback.luau` after changing the gift for coming back (`ComebackCore`, its service or controller) or how the daily streak slips; `cheats.luau` after changing `bodyWatch`, `isRealPoint`, the grid's queries or `blink/postprocess.py`, or adding an ability or trick that moves a body. `Balance.md` is the method and the numbers to keep, section 9 the order of a rebalance. After changing
  the crowd's contact, steering or tactics: `swarm.luau` (spacing, readability and surround: run `stand`, `side`,
  `run`, `heavy` and `errand`, a crowd from one side above all; `FLOW=1 KILL=4` with `stand`, `side`, `run` and
  `kite`, against `FLOW=0`, over three `SEED`s, for the bodies taken under; `DIRECTOR=1` against `HEALTH=1` with
  `kite mix`, `KITE_SPEED=16`, `MEASURE=120`, for the pacing), `passby.luau` (blows on a player running
  past, by difficulty and speed) and `warnings.luau` (warned attacks on a moving player).
