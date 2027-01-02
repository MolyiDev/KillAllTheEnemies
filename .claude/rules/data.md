---
paths:
  - "src/**/Server/**"
  - "src/Global/Data/**"
  - "src/Global/Types/**"
  - "src/Global/Shared/Core/**"
  - "blink/**"
  - "MainConfig.json"
  - "Commands.md"
  - "Analytics.md"
---

# Saves, live configs, networking, the console, data files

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
**A teleport is told to `VisitsService.MarkSent`** where it sets off (`LogOnboarding`'s `SentTo...` steps do it), or whoever it
takes is counted as having left; what a player did worth a line in their save is `VisitsService.Note`.

### Networking

Three Blink networks, each with its own **256-event id space** (ids are one byte; the 257th generates without an error
and breaks at runtime): `blink/.blink` for hot gameplay (both places), `blink/Meta.blink` for cold domains (`Configs`,
`Profile`, `Lobby`, `Console`), `blink/Classes.blink` for the abilities of every class after the Gargoyle (an ability a file; the main network has been full since 2026-12-30), required as `GlobalClient.NetworkMeta` / `GlobalServer.NetworkMeta` and `NetworkClasses`. Domain files live
in `blink/Client` and `blink/Server`, each imported by one network, never both. Single-value payloads are written bare
(`data: boolean`): `(boolean)` does not parse. Blink comments are `--`, not `//`. Never use plain RemoteEvents for game
traffic. `blink/postprocess.py` gives each player 120 events a second on each remote (240 at once) and drops the rest:
nothing honest may send more, so what is dragged or held is sent on a beat, never every frame. **An event takes one listener in a place**: a second `.On` replaces the first without a word (the rest's cards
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
with `Enabled = false` and switched on then. Enemies name their models (`ModelName`)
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
gives says `Bundle`: neither is sold for Gems or featured (Balance.md sections 2 and 10). One an achievement gives names it
(`Achievement`): without `IsBlackMarket` that is the only way to it, and **a better weapon of a tier is never won before a worse one** (each goal
holds the one before it: Balance.md section 17, `achievements.luau`).
