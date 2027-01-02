# Architecture

Per-system detail behind CLAUDE.md's Architecture section, read when working on that system; the rules that bind every
system stay in CLAUDE.md. Headings match CLAUDE.md's, so "Architecture.md, The run" finds its section.

## Architecture

### Where a kind lives (events, abilities, spells)

The user's rule, 2026-12-11, after comparing this game's events with Ballarc's quests: **the Services and Controllers
folders hold only systems.** A family of things one system runs (the run's events, the classes' abilities, the spell
guns) is that system's kinds, in its own folder, never a Service or Controller each:

```
Services/EventsService/init.luau, Types.luau, Shares.luau, Kinds/Treasure.luau, Totem.luau, ...
Controllers/EventsController/init.luau, Types.luau, Kinds/Treasure.luau, Totem.luau, ...
Services/AbilityService/init.luau, Types.luau, Kinds/BullRush.luau, ...
Controllers/AbilityController/init.luau, Types.luau, Kinds/BullRush.luau, ...
Services/WeaponService/init.luau, Spells/Eye.luau, Frog.luau, ...
Services/RelicsService/init.luau, Types.luau, Kinds/Shared.luau, Kinds/Proc.luau, Arc.luau, ...
```

- **Why nested, not a top-level folder per family** (Ballarc's `Server/Quests/MeteorShowerServer.luau` beside
  `Services/`): everything about a system is in one folder, its contract (`Types.luau`) beside the kinds that answer it;
  the path says who runs a kind (`EventsService/Kinds/Meteor`), so no `Server` / `Client` suffix is needed; and the top
  level keeps listing systems, not content. Ballarc spreads one system over four places (the service, `Quests/`,
  `QuestsCore` and data records naming module paths); ours is one folder a side.
- **The contract decides what `init.luau` may name.** `init.luau` loops over its `KINDS` table and never calls a kind
  by name for a lifecycle, a step or a rule (`Totem.Sink()`, `Hunt.Step(now)`, an `isAnyRunning()` listing each one).
  A rule that only some kinds need is a field of the contract (`Group`, `FirstRound`), not an `if kind == "Drill"`.
- **A kind is one file**, its look and pieces excepted: a client kind's effects and models stay in `Client/Utils`
  (`meteorFx`, `huntPieces`), which the offline films (`Assets/effects/*/preview.sh`) load whole.
- **What two kinds both do is a leaf beside them** (`EventsService/Shares`, `AbilityController/Local`), never copied
  into each: the events had `playerOf` four times and the damage-share bar twice before 2026-12-11.
- **The HUD reads a kind through its system** (`EventsController.Meteor.Bar`), never by requiring a kind's file.
- **When a second member of a family is added as its own system, stop and make the family kinds first.** That is how
  the events went wrong: the treasure in `init.luau`, then the Totem, the hunt, the shower and the drill each as a new
  Controller and one more line in every `init.luau` list.

### Free trials (the shop's TRY)

`TrialsCore` (the rules, both sides), `GlobalServer/Utils/freeTrials` (writes on a profile's draft), `TrialsService`
(start, tell, end), the shop's `Parts.Try`, `TrialWords` and the TRY question in `Popup`, `Receipts.Trial`, and the
lobby's `TrialsController` (the last question, `Question`). The game's own trials, never Roblox's pass trials (their Try
is in Roblox's Shop, which the game turns off with every Roblox UI; `ShopCore.TRIALS`, `passTrials`). Check: `lune run
tools/lune/trials.luau "$PWD"`; console `trials end|clear`.

- **Only the STYLE PASS has one** (the user's, 2026-12-19; COLORS until 2026-12-20, still `"Colors"` in code, the save
  and on Roblox's ids): a day of real time (`TrialsCore.SECONDS`), once a player, never once held, and bought at any
  time during it. It gives all the pass does, paint and ADJUST. **Offered only to a player with something of theirs to
  paint or move** (`TrialsCore.HasStylable`: a piece or cosmetic earned or bought, never the one everybody has): the server sends
  which offers may start with `Shop.Trials`, so TRY appears once the first one is owned. Class bundles had one game each and were taken out: a bundle sells on
  the wish to see its class in a real match, which a free match answers, and the class is sold for Gems already.
- **TRY**: between GIFT and BUY on the offer card, gold; its question (the shared `UI/Dialog`) says what it gives and
  for how long; the server starts it and answers `Shop.TrialStarted` (the card leaves, a receipt as a purchase's lands:
  FREE TRIAL!, the length on the ribbon, LET'S GO!) and `Shop.Trials` (the state every screen reads: TRY turns steel
  and counts down).
- **Nothing is lent**: paint and ADJUST show only with the pass or a trial on (`EquipmentService.canStyle`); a timed end redraws
  the player (`TrialsService`'s wait), in a match too. Paint kept past it stays in the save, on worn looks and in
  outfits, and comes back with the pass (Paint, below); NO THANKS takes none of it (the user's, 2026-12-19). Kept paint
  goes back on without the pass (`EquipmentCore.IsKeptPaint`, the locker's `Parts.AddsPaint`), so an outfit painted
  during the trial is still worn after it, in its looks' own colours.
- **The toast**: once TRY may start, `TrialsController`'s toast (`Toast`) tells of it on the right, in the surprise
  gift's place and its look (FREE TRIAL, the offer's picture, TRY, the length): once a lobby visit, after the lobby has
  been clear 1.5 s, yielding to the gift, a party's invite and a title won (covered while it is up, it is lost for the visit). TRY opens
  the offer card with its question (`ShopController.ShowTrial`, as the card's buttons deal in); the X turns it down for
  good (`Shop.TrialDeclined`, `TProfile.TrialsDeclined`, sent back in `Shop.Trials`); run out, it comes again next
  visit. `trials clear` forgets the turn-downs too. Story: `tools/uimatt/TrialToast.story.luau`.
- **Bought during it**: `ShopService.grant` settles it (`freeTrials.End(..., true)`): no question at its end.
- **The question**: a trial over, not bought, not answered: DID YOU LIKE IT?, its picture, NO THANKS or its price
  (`ShopController.PriceButton`), once the lobby is clear (no screen, receipt, results or pod); answered either way
  (`Shop.TrialAsked`), never asked again.

### The Starter Pack's five days

`StarterPackController` (init, `Badge`, `Pieces`), after Survive a Million Monkeys' lobby (the user's, 2026-12-21). Films:
`Assets/ui/starter_badge/scenes.py`; UI.md, "The Starter Pack's badge".

- **Its clock** (`TProfile.StarterEndsAt`, `ShopCore.STARTER_SECONDS`) starts in the first lobby a player loads into with a
  match behind them, the tutorial's not counted (`ShopService.startStarterClock`, `LastMatch`), held already or not, and is sent in `Shop.State`.
  **Before it starts the badge is up all the same, with the pack's price where its time would stand** (2026-12-27, a player's
  report and the user's yes: a new player opened the shop four times in their first lobby with no badge in it), from the
  first lobby after the tutorial, once GOOBER's part and his last line are over (`lobbyGuide.IsTalking`). It waits for
  `Shop.State` (`ShopController.StarterEndsAt` is nil until then, 0 with no clock): before it everything looks unowned.
- **The deadline is a real one**: past it the badge, the shop's card, the offer card and the pack's gift are gone
  (`ShopCore.IsOver`, `ShopController/Parts.IsOffered`; the server refuses the gift). So it is sold by a developer product
  (`EProducts.StarterPack`, made by `tools/shop/starter_pack.py`): a game pass stays for sale on the game's page. The old
  pass is off sale and still counts for whoever bought it: **an offer with both ids is sold by its product and held as a
  pass**. A receipt is granted whatever the clock says, a second copy paid as its Robux in Gems.
- **The badge** bursts in once a visit, once the lobby has been clear longer than any toast waits, comes and goes with the
  HUD, and steps aside for a card or toast on the right and in the range. The player list stops above it. On a pad it
  has the toasts' button (L2), never the selection.
- `starterpack <seconds>|clear` sets or forgets the clock (cleared, the badge comes in again with its price).
- **Once the pack is held or over the badge is a bundle's** (2026-12-21, the user's; the Lich's seen in a Lobby playtest,
  its press not made there): one of `ShopCore.BADGE_BUNDLES` the player does not hold, another each UTC day
  (`ShopCore.BundleOn`, `ShopController.BundleOfDay`), with the price they pay (`PriceOf`) in the clock's place, since a
  bundle does not run out. **One offer a visit**: bought or over, nothing takes its place until the next. Nobody sees a
  bundle before the pack is behind them.
- What differs by offer is its look (`StarterPackController/Looks`: pieces, flights, each thing's `Act`, colours). A new
  bundle: its picture in `Assets/ui/rendered/bundles/bundles.py`, `layers.py <name>` then `--upload`, a look, a line in
  `BADGE_BUNDLES`; filmed by `film.py`. To see one with every bundle held, fire `Shop.State` at the client from the
  playtest's server with a made-up owned list (nothing is saved), and put the real one back.

### Persistence

`DatabaseService` holds the profile, `PurchasesService` is the one `ProcessReceipt`, `ShopService` the offers, passes and
gifts. Grants of play reach the DataStore with the autosave (150 s) or the close. **What was paid for with Robux is
written before Roblox is told it was granted**, since a receipt told granted never comes again:

1. The receipt's handler and its id go into the cache in one `Update`, so the player has it in the same frame and
   `afterGrant` runs (a revive, a nuke).
2. `DatabaseService.SaveAsync(player)` writes the profile and yields until it is there. One save a player at a time, 6 s
   after the document's last write at the soonest (the autosave's counts); everybody who asks meanwhile shares the next.
3. Written: `PurchaseGranted`. Not written (an outage, the lock lost): `NotProcessedYet`. The receipt comes back, is
   found in the cache, and is only saved and answered: neither its grant nor its `afterGrant` runs twice. A server that
   died first leaves nothing in the store, and the next one grants it.

`SaveAsync` is called in four places and stays there: a receipt, a gift picked (before its dialog opens), a gift sent, a
gift taken out of the inbox. Never for Gems, drops or a pass (`syncPasses` asks Roblox for those again on every load).

- **What Roblox does** (its docs and staff, read 2026-12-16): a receipt is sent as it is bought, at the buyer's next
  purchase and as they join any server; staff say it is polled every 10 s too. `ProcessReceipt` may yield with no limit
  (past 10 s the console says "already being processed", harmless). **An unanswered receipt is never refunded.** So a
  handler that returns false keeps the buyer's Robux until a later try can grant it: decline only what one can.
- **A receipt left by another server comes before the profile is open** (a crashed server holds the lock, about 15 s to
  be given up on), so it waits for the profile rather than being declined.
- **A lock lost is lost for good** (`guardSessions`, round the DataStore DocumentService is given): DocumentService
  refuses to save over a lock another session holds, but wrote over that session's save once it had closed. A close that
  failed leaves an autosave running here, which then put back a profile without what was bought in the other server.
- **A damaged save is repaired, never refused** (2026-12-19; run headless, not playtested): every open runs `repair`
  (DEFAULT's keys filled in or put back where a type is wrong, `OPTIONAL_TYPES`' keys of a wrong type back to nil, a
  migration that threw handed on whole by `guarded`), and anything replaced keeps the save as it was read in
  `Recovery.Backup`. The server logs an error, and the player is told in either place once the loading screen lifts
  (`Profile.Recovered`, `GlobalClient/Controllers/SaveNoticeController`: a notice over everything that only a hold
  closes) until they have held it through (`Profile.RecoveryTold`), and `savebackup` shows, puts back (purchases
  joined, never lost), writes a mended value (`set`, checked by `DatabaseService.Check`) or drops it, offline too
  (`DatabaseService.ReadUser`, `UpdateUser`). Only a save from a newer server is refused: "repaired" here it would roll
  the player back.
- **A save's error report is enough to fix it from** (2026-12-19, the user's: whoever reads the error report, a person
  or a program, acts on the line alone): who (user id and name), the store and key, the place, its version and the
  server, each value that was wrong (cut to 100 characters) and what it became, and the commands; a mended write adds
  the calls in our code that wrote it (`traceOf`), a failed migration its own trace.
- **Every write is checked before it is kept** (`settle`, in `Update`): a NaN or infinite number goes back to what it
  was, a wrong type or anything a DataStore cannot hold puts that key back, and an error is logged. One such value
  once stopped every save of its player for the visit (DocumentService's autosave and close threw on it). A top-level
  table a write left alone stays the same table, so `OnProfileChanged(player, profile, old)`'s listeners skip with
  `profile.X == old.X`; a write made every second names what it changes (`Update(player, mutate, { "Feats" })`) and
  clones only that.
- **The server's close is ours** (`bindToClose = false`): it kicks everybody, so their leave hooks write the run before
  their saves close, then closes what is left within 25 s. A close that fails is tried again (5 s to 2 min), and a
  player back on this server meanwhile takes the save still open. A store that will not answer is tried for 60 s before
  the player is sent away.
- **A gift's steps**, each saved before the next starts: the pick (`PendingGift`), the receipt with `GiftsOut`, the
  receiver's inbox, their profile (a receipt of its own, `gift:<id>`), the inbox emptied. An offer the receiver's server
  does not know stays in the inbox.
- **What can be given is `ShopCore.GIFTS`** (2026-12-25): the shop's offers, then the black market's weapons; the network's
  offer indexes are in it. A slot and a market weapon say `HasOwnGrant`: bought for oneself they are granted by their
  own service, and `ShopService` grants only the gift. Their products are `tools/shop/create_gifts.py`'s.
- **A gift reaches a friend who is not in the server** (2026-12-25; run headless with crashes at each step, the list opened
  in an AFK playtest, never paid for live): the absent friend's save is only read (is there one, do they hold it:
  `checkPick`), never written, since their own server may hold it open; the inbox is theirs to take. A lobby they stand
  in is told over MessagingService; else they take it as they next load into a lobby. **Never in a match**: nothing there
  shows a gift, so one would come in silently. Refused: no friend, never played (it could wait for ever), and what they
  hold already, the gifts waiting for them counted (`isFilled`: every slot sold open or on its way; the levels' slots are never sold).
  **A pass that is a paid random item is never sold for somebody who may not have it, nor turned into Gems without the
  giver knowing** (the user's, 2026-12-25): PolicyService answers only for players here, so its last word is kept in each save
  (`TProfile.IsRandomRestricted`) and read for a friend who is away; no word yet is a no. Every refusal is an
  `EGiftResult`, said on the row before anything is paid.
- **Every key of one player's data is `User_<id>`** (`GlobalServer/Utils/userKey`: the profile, the gift and invite
  inboxes, every leaderboard), each write storing the id beside it, so Roblox deletes it by itself on a
  right-to-be-forgotten request once the universe's templates are published (`tools/rtbf/templates.py`, read off the
  code). A new store of one player's data is keyed the same way and gets a line in that tool (2026-12-17; run headless).
- **What is bought for a run is given in that run or paid in Gems in the lobby** (2026-12-16; run headless, not
  playtested). The run's products (revives, HEAL ALL, NUKE, CHARGE NOW, Gold, the doubling, the pad's weapon) and their
  prices are `RunProductsCore`, the one list the HUD's tags and the lobby read; one missing there fails as the match
  loads.
  - **A match gives only what was asked for in its own run**: `PurchasesService.RegisterForRun`, with `Prompt` (the
    server opens the dialog) or `Ask` (the client is about to: `Shop.Asked`, sent by the HUD first; WATCH AD). A receipt
    left by another server comes as the player joins, before they can ask for anything, and is marked as not from here
    the first time it is heard of, so it stays out even once they ask for the same product. PLAY AGAIN forgets what was
    asked (`ForgetAsked`). One asked for in this run that cannot be given yet (NUKE with nothing to kill) still goes off
    later in the same run. **A new prompt for a run's product must go through one of the two, or it pays Gems in the
    lobby.**
  - **The lobby and the AFK world pay the rest** (`UndeliveredService`): `ShopCore.RobuxToGems` of the listed price, in
    the one write with the receipt. The listed price and not the receipt's `CurrencySpent`: every other thing paid back
    goes by it, a regional price would pay less than the screen said, and Studio spends nothing. An ad's doubling cost
    nobody anything, so it pays at most the last run's Gems. The dearest doubling pays what it would have doubled when
    that is more than its price, once a run (`TMatchRecord.IsDoubled`). The client is told by `Shop.Undelivered` (UI.md, "A Robux
    purchase's receipt").
  - Who gets what:

    | What happened | The player is left with |
    | --- | --- |
    | Given in the run, saved, answered or not | The item. The receipt is in the profile, so the lobby only answers it |
    | Given in the run, and the server died (or lost the profile) before the save | The item and its Gems: nothing is left that says it was given |
    | Never given (the run over, already up, left under the dialog, a crash first) | Its Gems, in the lobby |
    | Left over, and a match is reached first (a friend's invite, a reconnect) | Nothing goes off there; its Gems, in the next lobby |
    | Bought on the game's own page | Its Gems, in the lobby |
- **An outfit slot past the last** (a bundle opened it while the dialog was up) pays its Gems the same way, with the same
  card, as a restock with nothing left to roll does.
- **A join waits for the one before it** (`opening`, DatabaseService): a player who left while their document was being
  opened and came back to the same server had it closed under them by their first join, and everything they bought from
  then on was kept nowhere, yet answered. And a join whose player has gone never steals the lock: it was taking it from
  the server they were on.

`tools/lune/purchases.luau` plays all of it on the real services, lobbies and matches, with crashes, outages, shutdowns
and random runs: run it after changing a product's handler, a gift's path or how the profile is saved.

### Turning something off live

**At 3 a.m., something is broken in the live game: turn it off.** From the repo's root:

```
python3 tools/configs/upload.py --off Weapons "Eye Book"     turn it off
python3 tools/configs/upload.py --live                       what is off now, read back from Roblox
python3 tools/configs/upload.py --on Weapons "Eye Book"      turn it back on, once the fix is published
python3 tools/configs/upload.py --names Weapons              how the names are spelled (no kind: all of them)
```

- **It goes to the test universe, then straight on to the live game**: `--only test` stops at the test one, `--only prod`
  leaves it out (a failure on test stops the live one from being sent). Add `--dry-run` to see what would be sent.
- No publish and no restart: servers already running take it by themselves (Roblox tells each one the configs changed;
  how long that takes was not measured, expect about a minute).
- A wrong name, or one that can never be off, is refused before anything is sent, with the right spelling.
- **It worked** when the command ends with `verified 1 keys live` and `--live` lists the name. To see it in a live server,
  open its console (backquote) and type `switch`: it prints what that server has off.
- It asks for the live key's password (`tools/live_key.py`): run it in a terminal of your own. A Claude session runs it through
  `ask-terminal`. It needs `lune` on the PATH.
- **The tool will not run** (no lune, or `src` is broken halfway through an edit: it never sends a name it could not
  check): do it by hand in the Creator Hub, Configs, the `Disabled` key: add the name to its kind's list and publish. A
  name spelled wrong there does nothing, and the server's log says so.
- The command also writes the name into `MainConfig.json`'s `Disabled`. Commit that file later: whoever uploads next sends
  what the file says.

The kinds, and what a name in each does:

| Kind | Names | Off, right away | What a player has of it |
| --- | --- | --- | --- |
| `Weapons` | as shown: `Eye Book`, `AK-47` | not sold, claimed, levelled, tried, in a cocoon or on a pad; its bundle leaves the shop | from the next run its tier is the starter |
| `Classes` | `Lich`, `Mandrake` | not sold, raised or picked; its bundle leaves the shop | from the next run they are Human |
| `Maps` | `MapsCore.LIST`'s Name: `Baseplate` | closed; a waiting party goes to the first map left on | a run on it plays out, then the lobby |
| `Missions` | `Drill`, `Bravo`, `TRex` (`Crystals` stays on: a new player's only one) | CLOSED on the planet, not sold, and the story skips it; a waiting party goes to the host's furthest one open, one already on its way plays its map with no mission | a run plays out, then the lobby |
| `Difficulties` | `Normal`, `Hard`, `Nightmare`, `Hell` | closed; a waiting party plays the next easier one | a run plays out |
| `Enemies` | `Mummy`, `Egg Sac` (a boss's helpers too) | not spawned: what is still owed of a wave is drawn from the rest | those standing stay |
| `Bosses` | `Skeleton T-Rex`, `Spider Queen` | the map's other boss takes its turns | one that is up stays |
| `Events` | `Gem Drill`, `Gold Enemy` | never comes, **and one running ends at once** | what it paid is kept |
| `Relics`, `Upgrades` | `Evil Bomb`; `Fire Rate` | not rolled, not dealt | kept for the run |
| `Potions` | `Magic Bomb` | not brewed | not drunk, so not used up |
| `Equipment`, `Cosmetics` | `Rex Skull`; `Gargoyle Flight` | not dropped, sold or put on | from the next run it neither counts nor is drawn |
| `Products` | an offer's name or an `EProducts` key: `LichBundle`, `GemsSmall`, `NukeAll`, `QuickRevive` | not offered; `Gift` before an offer's name stops its gift alone | **a receipt is always granted** |
| `Systems` | below | below | |

`"all"` in a list is the whole kind (`--off Events all`). The lobby counts as "not in a run": there everything applies at
once. A player whose class or weapon is off is told so once a visit, in the line at the top of the lobby.

| System | Off |
| --- | --- |
| `BlackMarket` | the Web of Fortune takes nobody in and sells nothing, shards or Robux |
| `WeaponPads`, `Chests` | none turn up (the chests for sale sink; a boss leaves none) |
| `UpgradePod` | none comes and one out takes off; the hands stay owed until it is back |
| `MutationLab` | no brewing or dissolving, no potion drunk |
| `DailySpins`, `DailyRewards`, `LevelRewards`, `FreeRewards`, `Codes` | nothing claimed or sold there. **`DailyRewards` off for two days puts every streak back a week** |
| `Comeback` | WELCOME BACK does not open and its gift is not paid; who is owed it stays owed |
| `Missions` | missions neither count nor pay, achievements are neither finished nor paid |
| `Invites` | friends who come wait in the inbox, and pay once it is back |
| `AfkPay` | the AFK world pays nothing |
| `Gifts` | no offer bought for somebody else; one paid for still arrives |
| `Tricks` | worn pieces do nothing of themselves; their stats stay |
| `Emotes` | none is played or answered, no slot of the wheel sold |
| `LuckyDaps` | every dap is a plain one |
| `Leaderboards` | neither posted nor read; crowns stay as they are |
| `Executions` | a boss's kill is a plain down, no scene |
| `StoryScenes` | the missions' story scenes: a run opens with its pods alone, a boss with an entrance comes in his Intro, one with an ending falls in his Death clip |
| `HostPause` | the host's Roblox menu holds nothing |
| `BodyWatch` | a body flying or too fast is neither put back nor kept off the boards |
| `Burrowing` | no monster goes under to come up nearer, and no surges |
| `Deep` | nothing comes after wave 20: the map stays as it is, bosses come by kills and time as before (a run already going keeps what it began with) |
| `Tutorial` | new players start in the lobby instead of being sent to the tutorial's run; one already in it plays it out |

**What can never be off:** Human, each tier's starter weapon, the last map and the last difficulty. With every boss of a
map off its boss waves are plain ones (the rest after them still comes). With every type of a wave off, the map's
earliest type left on comes in its place; with all of them off, the Mummy, so a wave is never empty. A map or difficulty
off locks nothing behind it: what comes after asks for the nearest one before it that is on.

**How it works.** `Disabled` is one config key, read by `SwitchesService` and, relayed by ConfigsService, by
`SwitchesController`, both through `SwitchesCatalog.Resolve` (the names, taken from the data itself; what may never go), into
`SwitchesCore`, a leaf every Core may ask. It only takes away: a record that ships `Enabled = false` stays off whatever the
config says. `DataCore`'s lists stay whole, so no title's or the Index's total moves; **whatever deals, drops, sells,
spawns or takes an id from a client asks `SwitchesCore.IsOn` beside `Enabled`.**

- `IsOn` is what is offered now; `IsHeldOn` is what a player carries. In a match the second changes only as a run starts
  (`Settle`, in `MatchService.startMatch`; `HoldChanges`), so nothing leaves a player's hands mid-run. Saves are never
  touched: filter what is drawn or counted, never `EquipmentCore`'s or `LoadoutCore.PickedOf`'s reading of a save.
- The first value can come after a server has begun: the arena waits for it up to 5 s (`ConfigsCore.WaitFor`), then plays
  with everything on; what comes later applies as any change does.
- The black market's stock is still worked out on every side: a weapon off is stood in for in its own cocoon
  (`BlackMarketCore.Stock`), the other five unmoved. The server has a change first and refuses what it no longer sells.
- A screen asks `GlobalClient/UI/Switched` (the same questions through a vide source): what is off is not listed, or reads
  UNAVAILABLE to who owns it. A lobby screen whose system is off says it is closed (`LobbyController.IsClosed`).
- Try it in Studio with the console: `switch off Weapons "Eye Book"`, `switch on ...`, `switch clear` (Commands.md): it goes
  the same way as a live change, and the live config is not touched.
- **A new kind of thing players get, or a new system worth a switch**: its names in `SwitchesCatalog` (a system in `ESystems`),
  the check where it is given, then `lune run tools/lune/switches.luau "$PWD"`, which turns off each name, then all of
  them, and fails if a draw, stock, pool or loadout returns one or comes empty.

### The run (Game place)

#### MatchService and RoundService

- **MatchService**: arrival (handshake via `GlobalServer.Utils.JoinData`), run setup and teardown, the wipe, revive
  offers after a clear (`EProducts.Revive`, then `ReviveRun2` to 5 as the run has had more: `RunProductsCore.ReviveOf`;
  a cheaper one asked for again is refused and paid in the lobby as Gems). The results' REVIVE (`ReviveSquad`, the
  console's `revive` under the results) brings the whole squad back where each fell, built in the held match; as each
  body stands its blast (`EnemiesService.ReviveBlast`, a front like the nuke's) kills the crowd but a boss, a prop or a
  treasure body, paid to that body's player, and the first lets the match go into a beat of slow motion (VFX.md 111).
- **Pre-roll ads** (Roblox's, over a mobile join; `GlobalShared.Utils.playerPresence`): a run starts only once nobody here
  is behind one (`herePlayers`, 45 s at most from their join), so the squad comes down together. A player who joins a run
  already going has no body until their ad is over (`CharacterService`'s `arriving`: no revive gives them one either), as
  one nobody watches would be killed; a squad all down meanwhile is no wipe (`MatchService`'s `reviving`). Before the run the body loads behind the ad as ever. `LoadingScreen.client`'s
  `READY_CAP_SECONDS` (75) has to outlast that cap and the party's waits together.
- **RoundService** + **RoundCore**: wave sizes, scales, the boss, rewards (Gold, Gems, XP %, records per map and party
  category) paid once per clear; kill Gold on each kill with its coin picture (`Economy.Coins`), a jackpot now and
  then (`RoundCore.JACKPOT_*`: several kills' Gold thrown as a fountain). **A squad shares it** (`Utils/squadShare`,
  2026-12-22; Balance.md section 9, "How a squad shares a run"): part of a kill's Gold goes to the teammates in the fight
  who have made less than the killer, off the killer's own to the coin, paid four times a second with no coins of its own;
  a boss's is split among everybody who fought it. In the fight = standing, with a blow landed (`WeaponService/Hit`, an
  ability's) or a teammate healed in the last 12 s; `MutationService` and `OrderProgressService` read the same list.
  **A squad's wave is a whole solo wave a player** (`RoundCore.GetSquadScale`), spawned as many times faster
  (`squadPour`), and sized for the players playing (`squadShare.Squad`: none idle 3 minutes, so idle friends bring no
  bigger waves); a boss still grows for everybody present (`GetBossPartyScale`).
- **The boss comes on waves 20, 40, 60... and no other** (2027-01-01, the user's; from 2026-12-17 until then time could bring him on
  any wave). He comes `BOSS_ARRIVE_SECONDS` after his wave opens, however few of
  the bodies before are dead: until later the same day he waited for half of his wave's, and a squad skipping it met him on wave 22. His wave
  brings half its bodies (`WayCore.BOSS_WAVE_SHARE`), each worth twice, and is skipped by nobody. The HUD's bar is how many waves are behind
  (`RoundService`'s `waySteps`), never kills.
  **`WayCore` keeps the way there short for whoever plays** (Balance.md section 9, "Shorter waves"): a squad slower than the
  model's gets smaller waves, each body worth as much more Gold (`sizeForPace`, `bodyWorth`), and to wave 20 the next countdown starts
  with a quarter of the newest wave left (`WayCore.OpensNext`), as a skip's does, the wave still open. Its seconds are counted in
  countdowns and fights, never in a rest or under a console boss. That wave is a boss round for this run
  (`RoundService.IsBossRound`: his kill pays `RoundCore.GetBossKillGems`, a giant's his own, no event or chest for sale comes in it). Its fall
  starts the next way after the wave it came in (`endWay`) and owes the rest. **His wave goes on pouring in through his
  fight** (since 2026-12-20; for three days before that what the open waves still owed was dropped as he came), but under a giant,
  whose tide holds it to a few at a time until he falls (`RoundService.CapPour`, `DeepCore.TideAlive`). The rest opens once no wave is
  left open, and the waves go on from the countdown after it. **Anything keyed to the boss asks RoundService, never the wave number**: which boss is the run's
  count (`RoundCore.GetBoss(number)`, `RoundService.BossesBeaten`), its health its wave's
  (`RoundCore.GetBossHealthScale`, its numbers in `GlobalShared`'s `WaveHealthCore`, by which the index shows a giant's health on his wave too: a line of its own to wave 40, `BOSS_HEALTH`, then `LATER_BOSS_HEALTH` for every 20 waves past the 20th), and a difficulty opens on its kill
  (`MapsCore.BossBest`: the boss's number times 20 into `TProfile.DifficultyBest`, which saves from before read the
  same; a clear writes nothing there now), **of the run's mission alone** (2026-12-22: `RoundService.MissionName`, set by
  `MissionsService`; the keys are "Crystals:Hard", and a run with no mission opens none). The HUD's way (`Rounds.BossWay`) is (which boss, how full as bodies, the
  bodies it takes). The console's `wave` jumps as a run killing fast stands there: a boss every 20 waves fallen before.

#### UnstuckController (a body off the map or inside something)

From Ballarc's out-of-bounds guard, 2026-12-16. The player's own client looks at its body 5 times a second: off the
nav grid, its feet 2 studs under every floor of the 3 x 3 cells round it, or the middle of its root inside a solid that
holds still (`GetPartsInPart` on an unparented probe: it follows a wedge's or a mesh's real shape, where a box query
takes the air over a slope for solid), each for 2 game seconds, or its feet 12 studs under the map's lowest floor at
once, and it is stood on the nearest open floor with room for it, walked out along the grid's links from the floor
nearest its feet. On the client because the body's physics is its own and only it sees the set pieces it draws solid
(the upgrade pod's core, the Totem, the Siege's plinths, the weapon pad's step). An anchored body (down, seated in a
pod, held by a revive), a seated one and a stopped clock are left alone. A lone block is no test of it: the engine
lifts a body out on top of one at once; a body wedged where the engine cannot is.

The lobby and the AFK place have their own, on the server (`src/Lobby/Server/Services/CharacterService`): feet 15 studs
under the spawns' floor (both maps are walled, nothing stands under them) at once, or the root's middle inside a solid
for 2 s, and the body is stood on one of the map's SpawnLocations. On the server there because the lobby streams (a
client may not hold the spawns) and no lobby client draws a part that could trap a body.

**Roblox's Reset button kills nobody** (GlobalClient `CharacterController` hands it to `Characters.Restart` through
`ResetButtonCallback`): the server stands a free body again, the same body, in the lobby and the AFK place on a spawn
(off a seat first), in a match where its player last stepped out of a pod (`PodService.ExitOf`: the arrival's or a
rest's ramp foot; where their first body of the run spawned when no pod brought them). A body down, anchored (a pod's
seat, the Queen, a revive's hold) or in a scene stays where it is. It is how a player gets out of what the guards do
not catch (outside the walls on solid ground). At most once every 10 s (`GlobalShared/Utils/characterRestart`): the
client sends no press inside it and each server refuses one, a second early for the ping. **The button is never greyed
out for the cooldown**: `SetCore("ResetButtonCallback", false)` after a reset, even once `MenuClosed` has fired, left
Roblox's menu counted open with nothing on the screen, and a host's open menu holds the match (PauseService): measured
2026-12-16. `GetCore("ResetButtonCallback")` answers only whether the button is enabled: the hook is checked by
pressing it (Escape, R, Enter in a playtest).

#### PauseService (Roblox's menu holds the match)

Ported from Ballarc's, 2026-12-13. Every client tells the server when Roblox's menu opens or closes
(`GuiService.MenuOpened` / `MenuClosed`, `Game.MenuPause`); **only the host's holds the match** (`RestService.GetHost`:
the pad's host, else whoever has been here longest, the one who pauses the rests), only while `MatchService.State` is
`Running`, and it lets go when they close it or leave. The hold is `TimeCore.IsMenuPaused`, apart from the console's
`IsManualPaused` so neither lets go of the other: the target scale goes to 0 and every system that stops for the
console's `pause all` stops for it. `Game.MenuPaused` (the holder's UserId, 0 for nobody) drives `PauseController`:
the world greyed (a `ColorCorrectionEffect` in Lighting) and the PAUSED card (`PauseController/Card`, the
`EIcons.Pause` mark on a Panel as wide as its words, measured before it comes up (`Card.Measure`);
`tools/uimatt/Pause.story.luau`). The rest's PAUSE wears the same mark. It has no time limit: a host who walks away with the
menu open holds the squad until they close it or leave.

#### MissionsService (the run's mission)

What the run is for (PlanMissions.md), built 2026-12-16 with its first kind, **Break the Crystals**. The host picks it on the lobby's
mission map; the pad's token carries it (`TJoinData.TMessage.Mission`, read by `MatchService` into `MissionsService.Choose`), or
the console gives one (`mission crystals`). A run with none is survival as before.

- **A mission is data** (`Data/Missions`, `TData.TMission`: its words and picture, its place on the planet, its prize, its Count, the wave
  each stage comes on at the earliest, the level its host needs; `MissionsCore` is what both places ask) **and a kind**
  (`MissionsService/Kinds` answering `Types.luau`, drawn by `MissionsController/Kinds`). `Enabled = false` is one still to come: on the
  planet, locked.
- **Each is a chapter of the story** (the user's, 2026-12-20; PlanMissions.md, "The story through the missions"): its `Story` is the
  paragraph on its page on the planet (the queue's card keeps the one-line `Goal`), and `MissionsController` has GOOBER say its `Brief`
  over the HUD as the run takes it on (wave 1, a late joiner's arrival, the console's `mission`) and its `Debrief` as it is done, kept
  while the HUD is hidden (`UiFade.IsHidden`: a scene, the black before the pods) so it never takes a scene's letterbox. Each line is
  voiced (`BravoVoices/round3/ship.py`'s `MISSIONS`): a line whose words change is silent until it is shipped again, and a new
  mission's two go in `warmAssets` (the Brief with every run's pod lines, the Debrief as `MISSIONS`' `Voice`), or they start late.
- **Which map each is on** (the user's, 2026-12-23): Break the Crystals and Guard the Drill on the Spider Cave, Rescue Bravo (not
  built) and the T-Rex on the Fossil Dig. **A boss is asked for only where a mission is played**: `IndexCore.IsBossPlayed` reads the missions' bosses, and the index's pages,
  the achievements' 100% (`TitlesCore.ASKS_FOR_BOSS`) and the orders dealt (`OrdersCore`) follow it by themselves, so a mission moved or built needs no
  edit there. `MapsCore.DEFAULT` is where a server plays that knows no better; the tutorial's own map is `MapsCore.TUTORIAL`.
- **Bosses by mission** (2026-12-24): `TMission.Bosses` takes the map's place (`MapsCore`'s `Bosses`; the map's again where none of the mission's can come: `RoundCore.GetBoss`). Each mission has one, which comes back for as long as
  the run goes on, the Crystal T-Rex too (the user's: the Spider Queen after him "does not have any sense"), his armor whole again. The one
  answer to "which boss comes next" is `RoundService.NextBoss()` on the server and `Client/Utils/nextBoss.Of()` on the client. A boss with `TEnemy.VersionOf` (the Broken and the Crystal T-Rex) is the T-Rex to
  the orders, the drops and the titles (`DataCore.KindOf`). **The index lists each as itself** (the user's, 2026-12-25): the bosses its missions bring, with a card, kills and
  a prize of their own (`IndexCore`), and the plain T-Rex, the tutorial's alone, his. **The four giants past wave 20 have theirs, last, only where `MapsCore.HasDeep()`**:
  elsewhere they are in no page, total, prize or message to the lobby, whatever a save holds (`IndexCore.ENEMIES`). Two more things tell them apart:
  **each version has an achievement of its own**, BONE TO PICK for the Broken one (he gets away) and EXTINCT for the Crystal one's death (`TProfile.BossFights` counts a version under its own name
  beside the boss's, and every total passes those by), so each waits, out of 100% and off the index's page, until a mission has that version; and the
  analytics log each by its own name, so their fight times never mix.
- **The mission is told as it is chosen** (`Missions.State` before the first run begins, so its opening is fetched under the loading screen) and
  begun with `RoundService.OnRunBegan`, before the first countdown, so the map is as the mission has it at the landing. The HUD's plate, its
  banner and GOOBER's `Brief` still wait for wave 1 (`MissionsController.Goal`, `tellBegun`).
- **Defeat the T-Rex** (`Kinds/TRex`, 2026-12-24): a stage is one ambush of about 15 s for one piece of armor (tail, back,
  head), at `StageRounds` while the wave goes on (`BossService.BeginAmbush`, `Tags.Ambush`: never a round's boss, never killed). It is the
  exception to "apart from the events", being seconds long: he comes with none on or due (`EventsService.IsBusy`), holds them and the pod off
  (`HoldForMission`), and as a boss's way fills he goes under while the boss waits for his body to be gone
  (`RoundService.HoldBossArrival(isHeld, holder)`, held by name). Gone under uncracked he keeps the damage and comes a wave later
  (`TMissionKind.ComesBack`). **It is done by his death alone** (`TMissionKind.IsWon`), cracked or not, on the frame after the kill: the
  boss's own rest follows, so the pods bring the prize. It cannot hang while the waves are fought: a boss taken away comes again, and with
  him switched off or his model missing the boss that came in his place finishes it. A piece's health is 475 at wave 1 times the waves' and
  the party's scale and 1 / 1.15 / 1.3 / 1.5 by difficulty: 6 to 12 s of the average solo player's free guns on Normal. A crack pays an
  event's pot, split by damage. On the wire it shares `CrystalHealth` and `CrystalBroken` with the giant crystals
  (`MissionsController/PieceEvents`; speed 0 is his). `tools/lune/trexmission.luau` plays eleven paces of it.
- **Rescue Bravo** (`Kinds/Bravo`, `Troopers`, 2026-12-24): the four stand shut in giant crystals from the landing and the breaker falls 3 s
  after wave 1 opens (`breakerTune.SITES`: a place of its own a map, on the dig the tutorial's own, the trader's stall moved aside for the whole mission (`StoryScenesCore.ShopBy`, `arenaMap.MoveStall`); else open floor near the squad). A stage is one of them: three carriers (the wave's draw at 4 times its
  health, glowing in the breaker's blue, each with a piece of its key), each kill's piece flies in by itself, and the third begins an opening of 14.4 s
  (`breakerTune`'s beats, both sides read them) in which the crystal raises the dead (`Tags.Cursed`: no Gold), more of them each opening, and the last two answer a strike with a Stone Colossus that is the wave's own body (`breakerTune.ANGER`; on the wire a `BravoRaised` with its last word true, 0.5 s before he climbs out). Only kills move it, a carrier taken
  off with no kill comes again, and it cannot be lost. A trooper freed pays a Gold Zombie's pot and walks with a player for the rest of the run: **no body in the ECS**, only a
  place the server moves over that player's flowfield and sends 10 times a second (`BravoMoves`), so nothing targets or hurts them. **Their damage is a share of the
  squad's**: 10% each of what it has dealt lately, with a floor, banked while they have nothing in sight, credited to the player they follow. Drawn by
  `Client/Utils/breakerShow` (crystals, breaker, key), `breakerAnswer` (the crack a Colossus comes by), `breakerCharge`, `breakerRay`, `breakerBlast`, `breakerFrames`, `breakerPieces`, `bravoAllies` (the four, shut in by `bravoShut`, which the tutorial's field shares).
  **Each trooper out acts a scene on the spot** (2026-12-24, `Utils/bravoHome`: `Acts` the films' acting engine, `Stage` one scene as it plays, `Kit` its effects, one module a trooper; films and brief
  `Assets/cinematics/bravo_home/`, `INGAME.md` how it stands in the code): nobody's camera or controls are taken and nothing in it is worked out from a player but a head turned to the nearest. Its ground
  (where they land and end, `Shared/Utils/bravoOut`) is read by both sides, so the server stands them where the scene leaves them until `bravoOut.FREE`, and the acted body goes over to the live one in 0.32 s.
  Doc stays by Kane's crystal from his own until it opens (`Troopers.Post`), for the two's dap: left palms at arm's length, **never an embrace** (the user's); small dead come up round them and its blast takes them
  (`Kinds/Bravo.raiseForDap`, `blowDap`), on it the card SQUAD BRAVO IS BACK TOGETHER! (`Announce`'s `DEEDS.Bravo`).
  **The first rest with all four out begins with the group hug and GOOBER's photo** (`RestService.stepHug`, `Shared/Utils/bravoHug`, the clients' `ReunionController`, `bravoHome/Hug` playing `HugScene`), the match held 11.65 s, then the pods.
  **They go home with the last ones** (`PodService.Extract` with everybody in it: `bravoHome/Home`, 17 s, four more pods) and **see off whoever leaves early** (`bravoHome/SeeOff`: whoever stays keeps their own camera, the four stay on);
  both are played by `PodController/Farewell`, on the Fossil Dig alone (`PodCore.HomePods`). A kind
  that stands things where a story scene's camera looks answers `SetHidden` (`StoryScenesController` calls it round every scene).
- **It is apart from the run's events** (the user's, 2026-12-16: "it should be something apart and have the events on top of it"; it took
  their one slot for its first day). `MissionsService` steps its kind itself; an event, the upgrade pod or a boss comes
  while a stage stands, as in any run. Two things on the map at once keep off each other through `mapRoom.Hold(key, at, radius)`, which
  every placer already asks in `IsClear`: the totem, the drill, the Crusher, the siege, the upgrade pod and each crystal hold theirs from
  the moment they are let fall; mounds and meteors' crystals are seen by their walled nodes (`navFoot.IsOpen`).
- **Under a boss and through a rest** (`RoundService.IsRestTime`: owed or open) a stage eases off (the crystals raise nothing, the drill
  draws no crowd and takes no bites) and none starts; he never waits for one.
- **A stage comes once its wave has opened**, the countdown after it counting: on auto-skip an early wave is skipped the frame it
  opens, and a stage waiting for the fight came at wave 6 instead of 3. The next is at least `ROUNDS_BETWEEN` (2) waves after the last
  was done, so holding a wave open gets nobody further. A stage never ends but by being done.
- **The rests**: every boss's fall brings one, the mission done or not (the user's, 2026-12-20: the stall missing after a boss felt
  strange). EXTRACT before it is done goes home without its prize: the pod's tip warns MISSION NOT DONE under its line
  (`RestController.ChoiceTip`, `nearTip.TInfo.Warning`), the EXTRACTED panel's mission plate says MISSION NOT DONE, and the analytics
  log `ExtractedEarly`. **A rest comes after a boss and after nothing else** (the user's, 2027-01-01: one opened on wave 31 as a mission was done): done after a
  boss, its prize waits for the next one's rest, which opens once no event, upgrade pod or loaner is on the map
  (`HoldRestArrival`; no new one comes while it is owed).
- **Its prize** (`MissionsCore.PrizeOf`: 100 Gems and 20% of a level on Normal, x1.5, x2 and x3 above) is paid by `MatchService` as a pod
  takes the player home with it done, beside the extraction bonus and **never through `EconomyService.AddGameplayGems`**, which
  scales by difficulty itself. The pod's prompt and the EXTRACTED card say it. A squad that falls loses it. With it comes one
  roll for a piece of squad Bravo's armor (`EquipmentDropsService.RollMission`, PlanEquipment.md section 5; its Id goes
  with `Cutscenes.Extracted`, and the panel plays it: UI.md, The roll for armor).
- **The crystals**: two giant crystals a stage, shot from any range in any order, each raising its own dead (`Tags.Cursed`: they
  pay nothing) until broken. Broken, its dead go as its burst reaches them; the sixth's burst takes the whole crowd but a boss, its kills
  its breaker's (`MissionsService/Bursts`, the drill's and Bravo's too: nearest first, 10 a step at most, the boss they call held till
  the last has fallen). A pair pays what an event does (the Gold Zombie's jackpot, half a crystal, by damage).
- **The drill** (Guard the Drill, built 2026-12-16; its model is in the Game place, run once in Studio by probe, not yet judged by eye): a giant drill (50 studs tall, `megaDrillTune`) lands at a site a
  stage, three in all, its floor found anywhere 35 studs square. **One ring (`RING`, 40 studs) is the whole mission**: a player standing in it
  fills it in 60 s, one as fast as four (the user's, 2026-12-26: only being inside is asked, `FILL_SECONDS`), a kill inside it,
  whoever's and cursed ones too, is FUEL on top (`EnemiesService.AddKillTaker`, which takes none: each pays as ever), and a player standing in it
  repairs it, with no prompt (the user's, 2026-12-16). Kills alone take 2.6 of its wave's bodies, in eight whole cells (1.3 while kills were all
  it ran on). With fewer than 4 monsters near and a player inside it digs up two of the wave's every 5 s (`MissionsService/Raises`, the crystals' and Bravo's too: they pay nothing), and
  a rest's quiet fills nothing, so waiting on a wave's last monster is no safer. The crowd bites it (a ward
  whose own health never drops: `bitten` keeps the mission's), a bite lessened by how far the crowd is past its wave's count. At nothing
  it **breaks down**: nothing fills it, nobody goes for it (`SetPull`), until it is whole again (8 s for one player, kept if they walk out), which
  throws the crowd. Full, it winds up 1.5 s and bursts over 60 studs; the third's takes the map. Nothing bites it under a boss. Each site
  pays everybody alike, an event's jackpot between them. `tools/lune/megadrill.luau` runs its rules against the real file.
- **A mission may keep one of the events out** (`TMissionKind.Without`, `EventsService.KeepOut`): the Gem Drill never comes while the
  drill's is still to do.
- **Its drawing** is `Client/Utils/megaDrillShow` (its ring's posts and floor in `megaDrillRing`, its colours and model in
  `megaDrillLook`; a cue that loops as long as a state lasts is `loopCue`, the Gem Drill's, the Crusher's and the siege's too) on `gemDrillPieces` (any drill of that rig: `TSpec`) and a `drillFx` kit (the Gem
  Drill's effects at any size and ore), filmed by `Assets/effects/megadrill/preview.sh land|feed|down|join|burst`. Its assets, as every
  mission's, are fetched as the run takes it on (`warmAssets.Mission`). Its sounds are its own (`Sounds.Events.Mega*`, Sounds.md),
  and the Gem Drill's slowed where it does the same thing.
- **Its network is Meta** (`blink/Server/Missions.blink`): the main one has 13 ids left.
- **The HUD** (`HudController/MissionPanel`): one plate by the HEALTH card for the whole run, opening downward on a stage's two bars while
  one is on the map (`MissionsController.Stage`, `PLATES` by mission): the pair's health, or the drill's fuel and health over a line that
  says what to do now (GET IN THE RING, STAY IN THE RING, GET CLOSE TO REPAIR, REPAIRING). The events keep the place under the wave.
- **Stand-ins**: the giant crystal is the meteor shower's cluster at twice its size (`meteorPieces.NewCrystal`'s `scale`), so its pixels are
  twice as big as the house's (Models.md 90) until it has a model of its own; its sounds are the shower's.
- Checked 2026-12-16 in playtests by probe: a treasure and the upgrade pod coming while a pair stood, the T-Rex at wave 20 over a pair
  that raised nothing until he fell, his fall bringing no rest, the rest waiting out an event after the last burst, the prize paid.
  Its drawing is filmed by `Assets/effects/missioncrystals/preview.sh fall|last`.

#### StoryScenesService (the missions' story scenes, 2026-12-24)

Which of the twelve plays (`EStoryScenes`), when, and what waits for it. The match is held under each (`CutsceneService`), the squad's hold skips it, and
the client is told by one message, `Missions.StoryScene` (the scene, the boss's body or 0, the stage's place and yaw).
`StoryScenesCore` has each one's seconds, its stage on the map it was filmed on and where its boss ends; on another map
`BossIntroService.SceneStage` lays it on a stage picked as for any boss.

- **An opening** (`Open`, asked by `MatchService`'s arrival) plays on every run of its mission, its boss beaten or not (the user, 2026-12-26: whoever has
  seen it holds to skip). The arrival after it is sent with its skip in the same frame (`PodService.Arrive`'s
  `isAfterOpening`, `CutsceneService.Skip`), so its last beat alone is seen, out of the opening's black.
- **The monsters an opening shows are really there as it ends** (the user's, 2026-12-24): a scene with `Stands` in `StoryScenesCore` (where each is as
  it ends, in the stage's frame) is followed by wave 1 at once, no countdown (`RoundService.BeginStanding`): its first bodies stand there, up, from under
  the black, told to everybody, as near where the scene left them as gives the squad room to breathe (the user's, 2026-12-24: at 15 studs they were on them in
  2.5 s): 55 studs to walk (`STAND_CLEAR`, by the floor's own ways) and 2 s standing before they come (`STAND_STILL`), so about 7 s, nobody hurt for the first 3; what
  the wave has over the spots pours in. Skipped or not alike. A body told of under a held match gets no packet: the client stands it facing the
  nearest player itself (`EnemiesController`'s `StandHeld`), or it would snap round with the first one.
- **An opening's pods are the squad's** (the user's, 2026-12-24): one a player, each where that player stands after it. The server picks the places
  (`StoryScenesCore.Pods`: the scene's own, or empty for the map's kept ones by the squad's size) and sends them with the scene and who sits in each; the client draws
  those, each with a copy of its player in the seat (`storyScene/Arrivals` on `PodController/Riders`; they came down empty until 2026-12-24), and leaves out the jolts of the rest. With places of its own (Rescue Bravo: round his hole, he bolts between them, so the map's kept ones will not
  do) the landing has been seen: `PodService.Arrive` stands the squad there facing the monsters and `PodController`'s `landSeen` stands this client's own body too (the
  server's word came after the view was given back, which then looked away from them) and gives the view back as the pods leave. At the kept ones (the cave) the arrival's last beat still plays: a pod there stands behind its player, and the view would come back inside it.
- **What the T-Rex's scenes leave on the dig stays for the run** (the user's, 2026-12-24; `Client/Utils/storyRemains`, by `StoryScenesController`'s `MARKS`): his
  print and trail, the floor he lifted and his holes, made once from each scene's own data on its stage and kept, so a skipped scene or a late joiner has them;
  none of it while a scene plays (each was filmed on bare ground). Rescue Bravo's hole stands open from the landing until he comes (`boreHoles.Stand`; the
  player's walls are `holeWalls`, the crowd's `Kinds/Bravo`'s `denNodes`), then filled and low like every hole that is fought over. In both his missions the
  stall and its pods are set up off all of it (`StoryScenesCore.ShopBy`: the one place on the dig with room; his bones lay in the shop before).
  Mission 4's opening leaves its broken floor and its hole closed (2026-12-26): a hole stands open only where `StoryScenesCore.HoleOn` has one. The ground is made ahead (`storyRemains.Prepare`, a thousandth of a second a frame once the map is in) and laid one thing a frame.
- **What a mission stands on the map stands in its opening**: `TMissionKind.Lay`, before the scene and again as the run begins (Bravo's crystals; the scene's
  stage, its trail and its dead are laid clear of them). The other scenes hide it (`MissionsController.SetHidden`).
- **An entrance** is `BossIntroService.Arrive`'s, in place of `Bosses.Intro`: the boss stands where the scene ends,
  `OnArriving` fires before any client is told (the ambushes' cracked armor goes on there), and players and monsters in
  his room are moved onto open floor past its edge, the monsters standing there already (`EnemiesService.Resurface`'s `isUp`).
- **A boss's two scenes play once a run** (the user's, 2026-12-24: a story is told once, however many waves the squad stays): back again he comes in his Intro and falls in his
  Death clip, the match in slow motion (`StoryScenesCore.EntranceOf` / `EndingOf`, told by `BossIntroService` and `StoryScenesService` what has been seen). A new run is a first time. **What a scene leaves stays only while it is true**:
  the Crystal T-Rex's bones until he comes back, the bone Queen's shell until the red one comes; the floor's marks stay. The Crystal T-Rex's Intro is the T-Rex's clip, seen from further back (`BossesCore`'s `crownShots`).
- **An ending comes BEFORE the kill.** The blow that puts him down is held (`EnemiesService.HoldDeath`): he stays at 1
  health, untouchable, `BossService.LetGo` drops whoever he was finishing, the scene plays, and as it ends, run out or skipped, the same kill goes
  through. So Gold, Gems, chests, pieces, achievements, the rest and the mission's end happen once, after the scene, and none of
  them knows of it. The killer gone, the kill is credited to whoever hurt him most, since a kill of nobody's pays
  nobody. Down as he fell, the squad has won: no wipe while `IsEnding`, nor while the kill's revives load.
- **`StoryScenesController`** (client) is what goes round a scene that `Client/Utils/storyScene` plays: crowd, bodies, HUD and music away,
  the black of a skip and of the hand over, the boss's body taken (`EnemiesController.TakeBody`, so the kill after it shows nothing), what stays lying
  (the Crystal T-Rex's bones, one plain mesh) and **the sunset** (`TMission.Sunset`, `Utils/missionDusk`): as far along as the way to its boss (`Rounds.BossWay`), his scenes' own sky while he is up; lifted just before his death
  plays, so the light the scene gives back is the day.
- **The Spider Queen's six** (Break the Crystals, Guard the Drill; 2026-12-24) need her cave (`IsBound` in `StoryScenesCore`: her webs, her den, its roof): anywhere else she comes in her Intro and falls in her Death clip,
  with her slow motion. Which scene a boss has here and now is asked of `StoryScenesCore.EntranceOf` / `EndingOf`, **never of its kit's `EntranceScene`**. The red Queen (`RedQueen`, 105) is the Spider Queen
  in another body (`VersionOf`: her clips' set and sounds, no drops of her own but the Egg Sac), with a fight of her own (below).
  Her kills are paid 34 studs from where she falls (`Tune.RESTS`): the stall's and the pods' held ground is under her, where no chest may rise.
- **The Red Queen's own fight** (in the Game place since 2026-12-24) is told apart by `TEnemyBoss.Swings`, never by her `AnimationSet`, which stays "Spider". The server's is
  `Server/Utils/redQueen`; the client's `BossController/RedQueen`, over `redQueenFx` (thread, swing, crash), `redQueenEggs` and `redQueenHaul`. Where she is on her thread is `BossesCore`'s on both sides. Her silk is red through `spiderFx.SetSilk`, set each frame she is there and given back once the last of it
  has fallen; what a player wears of her never takes it.
- **Her old shell** (`Client/Utils/hungShell`) hangs in the cave through Guard the Drill, from its opening (or the landing) until its boss comes, by whatever way. `StoryScenesController` works out where it hangs from the state of the run each time that moves, so a skip, a restart or somebody joining
  leaves nothing to undo; it is down under every scene, each of which has its own. One still mesh of 5,399 triangles, its thread four plain parts; its paint is dimmed and cooled (`TONE`): under the cave's lanterns bone as the fight's looked on fire (judged again when the cave went dark).
- **What an opening shows climbing out is the first wave** (`Stands`), the best seen in its last picture first: a squad of one stands only the first six.
  In her two openings the pods come down at the film's own places ("Her openings keep the film's places", below), and the arrival's last beat lands them at the map's: no monster stands within 12 studs of either.
- `mission scene <name>` in the console plays any of them alone. `lune run tools/lune/storyscenes.luau "$PWD"` after a change to
  any of this.

#### EventsService (the run's events)

PlanEvents.md section 6. Today the **treasure bodies** (`TEnemy.Treasure`: the Gold Zombie, the Gem Zombie), the
plan's Thief and Golden Monster in one, the **Cursed Totem**, the **treasure hunt**, the **meteor shower** and the **Gem
Drill**, each below. One event at a time, never one of the last one's group twice in a row (`init.luau`'s `startNext`).

- **Its layout** (2026-12-11, after the five events had grown as five Controllers and a treasure inlined in
  `init.luau`; "Where a kind lives" below): each event is a kind on both sides.
  - Server: `EventsService/Kinds/{Treasure,Totem,Hunt,Meteor,Drill}.luau` answer `EventsService/Types.luau`'s
    `TEventKind`: `Name` (the console's `event` word picks it), `Group` (the hunt and the shower are both "Dig"),
    `FirstRound`, `Start(complete, round, choice?)`, `Running()` (the `Data/Events` id it runs,
    nil when none), `Settles()` (the game clock its end's show plays to: its prize paid and its chest sunk, its wreck
    down; the boss, the pod and the next event wait for it as for `Running`), `SendState`, `Step(now, dt)`, `Sink()` (the console's `event clear`; a boss due waits for the event instead: `RoundService.HoldBossArrival`), `Stop()` (the run ended).
  - `init.luau` keeps only what every event shares: `KINDS` (drawn in its order, the first, the treasure, coming when
    no other may yet), when one comes, one at a time, the boss and pod rules, the index's `OnEventMet` /
    `OnEventCompleted`, and one Heartbeat stepping every kind. `EventsService.Start(name, choice?)` is the one way in
    (the console's `event gold|gem|totem|hunt|meteor|drill`, CommandsService's `EVENT_WORDS`). What kinds share is the
    leaf `EventsService/Shares` (the player behind a blow, the damage-share bar's top two, the jackpot split).
  - Client: `EventsController/Kinds/*` answer `EventsController/Types.luau` (`Step`, nothing else: each connects its
    own network events and `targetHits` as it loads, and reads this player's root off the character entity when it
    needs it); `init.luau` owns the Ignis lifecycle and one PreRender step, and hands each kind to the HUD by name
    (`EventsController.Meteor.Bar`, `EventsController.Totem.OnEnded`). Each kind's look stays in `Client/Utils`
    (`meteorFx`, `huntPieces`, `gemDrillShow`, ...): the offline films load that folder whole.
  - **A new event** is a kind on each side, a line in both `KINDS` tables, a `Data/Events` record and a console word.
    Nothing else in `init.luau` changes; if it has to, the change is to the contract, made for every kind.

- **Room at the cap** (PlanEvents.md section 10): every event body asks `RoundService.MakeRoom(count)` before it
  spawns. Past the cap it takes wave bodies out with no death (`EnemiesService.Remove`: no pay, no kill counted) and
  puts each back in its wave's `ToSpawn`, so the wave still owes it. It always takes one (the wave's own bodies, never
  a boss), best first by tier: no client holds it (`AOIService.IsShown`) and 30+ studs from every standing player;
  out of every camera that holds it (`AOIService.IsSeen`, at any distance) and 30+ studs off; any other, farthest
  first; last, one winding up a blow (`AttackWindup > 0`). A meteor with no loot needs no slot.

- **When**: from wave 4, every 2 or 3 waves, 6 to 11 game seconds into the wave, or once `EVERY_SECONDS` (60) of waves
  have run since the last one ended for a squad whose waves are long (2026-12-17); a Gem Zombie one time in four from
  its `IntroRound` (6). One at a time (`StartTreasure` refuses a second). Console: `event gold|gem`
  (`EventsService.Start`).
- **Never with a boss** (it is drawn on the boss's bar): none starts in a boss's wave or with a boss coming or up; one
  running digs the moment a boss's wave starts (its boss waits for the dig: `RoundService.HoldBossArrival`), and if a
  boss comes anyway (`RoundService.IsBossTime`) it is gone that frame.
- **Its body** comes on 30 to 46 studs from a standing player (`RoundService.PickSpawnPosition`), out of the wave's
  budget and counted toward no wave; health is a boss summon's (`RoundCore.GetSummonHealthScale`); it is shown to
  everyone (`ShowBodyToEveryone`) and outlined through walls, solid in its colour, for its whole life
  (`EnemiesController`'s `alwaysMarked`).
- **Its run** (`enemiesUpdate`'s `TTick.Flees`, `EnemyMovementService.SetFlee`): it is sent after a spot, a lure of
  radius 0 (id 3000) nobody else goes for, picked as the floor farthest by path from the nearest player with nobody
  standing nearer it; a new spot on arrival, every 5 s, or as a player gets nearer the spot than it. A player within
  16 studs bends its way straight away from them. It never attacks or goes for a barricade. `tools/lune/sim.luau`
  checks both (17 to 45 studs from the player in 3 s; 35 to 2 studs to its spot).
- **Its loot** (`RoundCore.GetTreasurePot`, for the party in the run as it comes on): 0.7 of the party's wave of Gold
  (its bodies and a clear each), or 10 Gems a player and half a Gem more a wave (Balance.md section 9). 40% of one
  player's part is spilled in up to ten even steps as its health runs down (`GetTreasureSpill`: fewer when a step
  would pay under 1), each to the player whose blow crossed it (`EnemiesService.OnEventHit`, fired for an event's
  body only). Each blow's damage is counted to its player from the health it took (the killing blow's, what was left, to
  the killer); the kill splits the rest of the pot by those shares: nothing to a player who never hit it, at least 1
  to one who did, what rounding leaves to the killer (with no player damage at all, everyone alike). Solo, that is the
  whole pot. Run out its `RunSeconds` and it digs where it stands for `DigSeconds`, still killable, then is gone with
  the rest.
- **Its bar** (`Events.TreasureShares`, to each player at most ten times a second while blows land): its health, the
  two who took the most (share of its max health and cut so far) and the player's own. A cut is the spills paid plus
  the jackpot's part by that share, read before any spill so it only climbs; the kill sends the split as paid.
  `EventsController.Treasure.Bar` keeps it, and the HUD draws it on the boss's bar in the boss's place
  (`HudController/BossBar`, UI.md "A treasure body on the boss bar").
- **The client** (`EventsController.Treasure`, look in `Client/Utils/treasureFx`): glints and a light on the body, a
  burst and the loot thrown at its taker each spill (`CoinsController.Throw`, the Wooden Chest's coins or Gems,
  Models.md 77, a teammate's flying into them), the dig (its set's Slam looped, a crater of floor chunks, the body
  driven under), the jackpot (VFX.md 84) and the banner's moments under the bar (`Announce`'s `GoldOn`, `GoldDown`
  counting this player's share, `GoldNone` for a player who never hit it, `GoldAway`, and the Gem ones).
- **Its mark on the screen** (`EdgeMarkController`, added by the kind as it starts): over its head while it is on
  screen, pinned to the screen's edge and pointing at it while it is not; jolted at each spill,
  ticking red over the last 5 s before it digs, shaking while it digs, bursting when killed, greying and sinking when it
  gets away. UI.md, "Edge marks".

**The Cursed Totem** (`EventsService/Kinds/Totem.luau`, the user's 2026-12-10: "it can come up from the sky and land on
the floor, make a crater and then it spawns enemies that are stronger, those enemies should not give gold nor any reward
... so the player cannot abuse it in any shape or form"):

- **Nothing it brings pays** (`Tags.Cursed`, on the totem and every body it raises): `EnemiesService.Kill` and
  `KillMultiple` leave a cursed body out of `OnEnemyDied` (Gold and its jackpot, orders, the index, lifesteal, brew
  energy, equipment tricks) and `OnEnemyKilled` (kills counted, leaderboards, the ultimate's charge), and a volley's
  kill count (`DamageMultiple`'s return, the Double Axe's heal) counts only kills that pay. The client lists them in
  `targetHits.Barren`, so nothing pictures a reward for one (the axe's soul). A new kill reward goes through those
  two signals or that count, or it must check `Tags.Cursed` itself.
- **Its prize** (the user's, 2026-12-10: "break the totem to receive a chest ... we will add the chests later"): the
  Gold Zombie's jackpot for its wave and party (`RoundCore.GetTreasurePot`, set as it lands), paid once when it breaks,
  split by the damage each player dealt it (`EventsService/Shares`, the treasure's own split; the breaking blow's
  player, from `OnEventHit`'s `isKilled`, takes what health it had left and the rounding). Paid by the event, never by
  its kill (`EconomyService.AddGold`, `Events.TotemEnded`'s amount to each player), so `Tags.Cursed` still holds. To be
  swapped for a chest (PlanEvents.md section 12).
- **Its body** is an enemy with no rig (`TEnemy.IsProp`: CursedTotem's data, 900 health on a boss summon's scale, a
  5.25 x 18 hitbox from its `CollisionSize`, the height its model is grown to), so every gun and ability hits it; `Tags.Rooted` keeps Push, Carry, Toss
  and Slow off it, and its step pins it where it fell. Its foot (a 3-stud circle) is a wall on the nav grid while it
  stands (`NavService.SetBlocked`, nodes a ward already walls left to the ward), so every field routes round it. Kept out of the lobby's index (its kill is never counted).
- **Its life**: it lands 22 to 34 studs from a standing player and 15 from every one, with nothing of the map in an
  8 x 18 x 8 box over its floor (`Server/Utils/mapRoom`), warned on the floor for 2.4 s
  (`Events.TotemFalling`); the landing hurts a standing player within 11 studs (24 times the wave's damage scale, no
  enemy as its source) and throws the monsters within 18 out and up. Then a raise 2.2 s after landing and every 4.5 s:
  2 of the wave's draw (+1 a player) on its own floor 7 to 13 studs round it (inside its magic circle), at 1.6 times the wave's health, 1.4 its
  damage and 1.15 its speed, while fewer than 6 (+2 a player) stand. Full, it holds uncharged (`TotemRaised` with no
  bodies and a negative time, so no client draws a charge, breath or cue toward a raise that will not come) until one of
  them goes, then charges a whole 4.5 s; each shown to everyone (`ShowBodyToEveryone`) and
  out of the cap. Broken, sunk after 60 s, or sunk by `event clear`: its monsters crumble
  nearest first over 0.3 s (killed by nobody, overkill). Console: `event totem`.
- **The client** (`EventsController.Totem`, look in `Client/Utils/totemFx`, VFX.md 85): its model from
  `ReplicatedStorage.Models.Events.CursedTotem` (Studio-owned, Models.md 76; stood on the bottom of its bounds and
  grown to its data's height, facing -Z; a plain block when missing), welded to one root, its Neon parts a steady
  crimson brightening toward a raise, its crystal and shards floating, turned to face this client's player as it
  falls, standing in a magic circle (VFX.md 85); a raised body glows and is outlined in the curse (`EnemiesController.SetGlow`, per body, on
  its own Highlight); its bar (`Events.TotemShares`, `EventsController.Totem.Bar`) on the boss's bar in the boss's place
  with the tag CURSE, then BROKEN! or SANK (`Types.TEventLook`), drawn with a treasure's seconds (before it sinks), cuts
  and YOUR LOOT for its prize; its Gold thrown out of it as a treasure's jackpot is (`CoinsController.Throw`); and the
  banners `TotemOn`, `TotemDown` (its Gold counted), `TotemNone`, `TotemGone`. Its
  cues under `Sounds.Events` (`TotemWarn`, `TotemFall`, `TotemLand`, `TotemHum` (looped, swelling and rising toward a
  raise), `TotemGather`, `TotemRaise`, `TotemCrack`, `TotemBreak`, `TotemSink`, `TotemCursePop`, and its data's own
  `TotemHit` in place of the zombies' hit) shipped (`Assets/sounds/Review/Totem`, every d).

**The treasure hunt** (`EventsService/Kinds/Hunt.luau`, the user's 2026-12-10: "dirt piles are stacked in the ground and
the player needs to find the ones with chests ... 1 chest per player ... shooting a dirt pile makes its health go down
and make it tinier until its cleared and reveals the chest ... The player needs to be at a certain distance"):

- **When**: one of the three kinds `startNext` draws (never the last one's), from its `FIRST_ROUND` (5). Console:
  `event hunt` (`EventsService.Start`).
- **Its mounds**: 3 and 3 a player (at most 21), a Wooden Chest under one a player (shuffled), **scattered over the
  whole map** (the user, 2026-12-10: "it should feel like a treasure hunt, right now I don't need to find anything"):
  each spot the farthest from those already picked of 12 nav nodes drawn at random (best-candidate sampling), on a
  floor some player's field reaches, level 5.5 studs every way, with nothing of the map in a 13 x 5 x 13 box over it
  (`Server/Utils/mapRoom`: a wall thinner than a nav cell falls between the grid's rays, and a mound rose inside one),
  16 from each other and from every player; off a nav grid, on a ring 16 to 60 studs round a player. They rise **one every 0.4 s** (a hunt builds up instead of landing at
  once). Each is an enemy with no rig (`TEnemy.IsProp`: DirtMound's data, 170
  health on a boss summon's scale, a 9 x 6.5 hitbox), `Tags.Cursed` (its kill pays nothing) and `Tags.Rooted`, shown
  to everyone, out of the wave's budget. Its foot (a 4.5-stud circle, `Server/Utils/navFoot`) is a wall on the nav grid
  while it stands, as the totem's is: with only the crowd's gap keeping monsters off it, every field ran through it
  and the crowd jammed against it (the user, 2026-12-10). Nothing throws monsters off a mound's spot as it rises, so
  one stood on waits and the next clear spot rises first (walled in, a monster would be seen walking out through it). Players walk
  through it (a mound to stand on would be a perch, Maps.md).
- **Dug only from near** (`TEnemy.HitReach`, 24 flat studs): `EnemiesService.Damage` and its volleys refuse a blow
  whose player stands farther (or nobody's) and fire `OnOutOfReach`; the hunt tells that player (`Events.HuntTooFar`,
  at most every 0.4 s a mound). A direct `Kill` (the Nuke All, an execute) is not checked: it digs the mound for its
  killer.
- **Steps**: a quarter of its health each (`Events.HuntStep`, telling from the first whether a chest is under it);
  dug out (its kill, `Events.HuntDug`), its chest opens 1.3 s later and pays (`Events.HuntOpened`, already credited):
  one player's part of the Gold Zombie's jackpot for the wave and party (`RoundCore.GetTreasurePot` over the chests)
  and half a Gem Zombie's in Gems (`AddGameplayGems`), each split by the damage dealt that mound (`Split.ByDamage`).
  A chest coming up throws the monsters within 16 studs of it out past 20 and up (`CHEST_THROW`, through
  `EventsService/Shockwave` as the Crystal Siege's burst does), walking at 35% of their speed for 2.5 s: its finder has
  its opening to themselves (the user, 2026-12-12); `huntFx.Shock` draws it (a square ring of dust and a skirt of puffs
  out along the floor).
- **Its end** (`Events.HuntEnded`, each player's Gold and Gems from it): every chest found and opened, 45 s from its
  start (90 until the user's 2026-12-11), `event clear` (the mounds left sink), or the run ending (gone; a chest already dug still
  pays).
- **Coins while digging** (the user, 2026-12-10: "so the players still feel rewarded for clearing a full pile and they
  don't leave it mid-way"): each step and the digging out throw 1 to 3 coins (at random) to the player whose blow made
  it, credited at once (`Events.HuntCoins`, drawn as a handful off the mound's top, `CoinsController.Throw`'s count):
  about 8 coins a mound. The coins of the mounds a hunt is expected to dig pay `COIN_SHARE` (35%) of its jackpot and its
  chests the rest (2026-12-11: at a Basic's kill Gold a coin, a solo hunt paid about 1.6 jackpots; Balance.md section
  9).
- **Multiplayer**: every player digs every mound the whole hunt, one who already has a chest too; each chest's loot is
  split by the damage dealt its own mound, so a fast player can take more than one and a player who dug none gets
  nothing (`HuntNone`).
- **The client** (`EventsController.Hunt`; the mounds, patches and chests are `Client/Utils/huntPieces`, the effects
  `huntFx`, filmed by `Assets/effects/hunt/preview.sh`): each mound stud Parts (the plaza's stud Texture, greyed
  browns: the arena's ColorCorrection saturates) in a low, wide heap of lumps off each other's middles and tipped every
  way, clods and two stones round its foot (five centred tiers read as dung, the user), standing on a patch of dug earth
  (a Decal, `Assets/effects/hunt/dirt_patch.py`, grown in with it and left lying 5 s where it was dug), built a layer
  at a time out of the floor, squashed and tipped by each
  blow and shrinking with the health it has, a layer blown off at each step in stud bricks (`thrownPieces`), a glint
  off one still to dig every 0.18 s; the chest (`ReplicatedStorage.Models.Events.WoodenChest`, Models.md 77, a Motor6D
  a bone turned by `Transform`) buried under it, its gold light leaking out at the first step it is told, up a notch at
  each, whole once dug, rattling, then popping open on the chest film's springs with its Gold and Gems fountaining to
  each taker (`CoinsController.Throw`) and their figures over it, standing 3.4 s and sinking. A blow from too far shows
  `DamageNumbersController.ShowWord` (TOO FAR! / GET CLOSER! / MOVE IN!), a grey dud where it landed and the stretch
  of its reach's edge nearest the player lit in gold on the floor (`Client/Utils/reachFx`, VFX.md 96; never the
  warnings' pink); an empty mound says EMPTY!. **No bar** (the user: "no need to have a healthbar on
  this one, just a custom announcement with the piles of dirt that are left and the timer"): its own panel
  (`HudController/HuntPanel`, from `EventsController.Hunt.Bar`) stands in the banners' place the whole hunt, a chest
  each lit as found, PILES LEFT and TIME LEFT (red and ticking over the last 10 s); at the end it stamps ALL FOUND! or
  TIME UP and leaves, and the closing banner (`HuntDone` with its Gold counted, `HuntNone`, `HuntGone`) lands where it
  stood. Its cues under `Sounds.Events` (`HuntRise`,
  `MoundHit` (its data's), `HuntStep`, `HuntReveal`, `HuntChestRise`, `HuntDig`, `HuntEmpty`, `HuntChestOpen`,
  `HuntTooFar`, `HuntSink`) are silent until a sound round ships them.

**The meteor shower** (`EventsService/Kinds/Meteor.luau`, PlanEvents.md section 6 item 7, the user's 2026-12-10: "a
meteorite rain that leave crystals on the floor and on shooted they give gems and coins ... the crystals also start
shining a lot and then they explode and damage"; its fall after a reference clip's meteor strike, in the house look):

- **When**: one of the kinds `startNext` draws, from its `FIRST_ROUND` (5); **it and the hunt count as one kind** for
  "never twice in a row" (both a walk out to dig at something). Console: `event meteor` (`EventsService.Start`).
- **Its meteors**: 9 and 3 a player (at most 22), one every 0.5 to 1.05 s, all out of one side of the sky
  (`Events.MeteorStarted`'s yaw; each client draws each meteor's path from its id, so all draw it alike). Each is warned
  on the floor 1.8 s (`Events.MeteorFalling`: the enemies' warning, the hitbox); 55% land within 6 studs of a standing
  player (a dodge), the rest 12 to 46 round one. A landing hurts a standing player within 8 studs (9 a crystal's; 7 up
  or down) for 18 times the wave's damage scale with no enemy as its source, and deals 50 times the wave's health scale
  to every monster within 5 more (by nobody: never an event's body or a boss), throwing the ones left out and up. A
  meteor with no crystal needs no slot.
- **Its crystals**: 2 and 1 a player (at most 6), spread through the shower (never the first), each on a spot 14 to 40
  studs from a standing player, 11 from every one and 18 from the other crystals, on floor some player's field reaches
  and level 4 studs round, with nothing of the map in a 10 x 8 x 10 box over it (`mapRoom`); no spot found, it lands
  plain. Each is an enemy with no rig (`TEnemy.IsProp`: MeteorCrystal's
  data, 210 health on a boss summon's scale, a 6 x 8 hitbox), `Tags.Cursed` (its kill pays nothing) and `Tags.Rooted`,
  shown to everyone, its slot taken by `RoundService.MakeRoom(1)` (PlanEvents.md section 10), pinned where it came
  down (`Events.MeteorCrystal`). Its foot (a 3-stud circle, `Server/Utils/navFoot`) is a wall on the nav grid while it
  stands, after its landing has thrown out who stood there.
- **Mined only from within its burst** (`TEnemy.HitReach` 15, the burst's radius: mining it is standing where it will
  burst), told when too far (`Events.MeteorTooFar`: the hunt's dud and reach edge, in cyan). A crystal is worth the Gold Zombie's jackpot for the wave and party
  over the crystals (`RoundCore.GetTreasurePot`) and half a Gem Zombie's in Gems (the hunt's measure). It is mined in
  five steps of its health: 60% of its Gold is paid over the first four to whoever's blow crossed each
  (`Events.MeteorStep`, credited; a blow from nobody pays nothing and the next player's takes the steps), its Gems
  spread over the steps and the end; mined out (its kill), the rest is its bonus, split by the damage each player dealt
  it (`Split.ByDamage`, `Events.MeteorMined`).
- **Its fuse**: 13 s from its landing it bursts (`Events.MeteorBurst`): a standing player within 15 studs is hurt for 28
  times the wave's damage scale, the monsters there take 110 times its health scale, and what was not mined is lost.
- **Its end** (`Events.MeteorEnded`, each player's Gold and Gems from it): every meteor down and every crystal mined or
  burst; `event clear` (its crystals fizzle, its meteors still falling burn up, unharmed); or the run
  ending (gone).
- **The client** (`EventsController.Meteor`; the meteors and the crystals (the uploaded models, Models.md 79 and 78) are
  `Client/Utils/meteorPieces`, the effects `meteorFx`, VFX.md 87, filmed by `Assets/effects/meteor/preview.sh`): each meteor's
  warning; the meteor (a heart alight in plates of dark rock that open on a quickening beat; a plain one fire, one
  carrying a crystal that crystal's colourway with its prisms in its breaks, both picked from the meteor's id) seen for its last 1.25 s tumbling down a straight path at about 38 degrees on its fire, sparks, ribbon and black smoke
  left hanging in the sky; its landing (its plates thrown out along their lines, below) and the view's shake and punch by distance; its crater of its own dark
  rock with embers, on a scorch. A crystal (one of four clusters of cut prisms on a rock in one of three colourways, by the id of the meteor it came on,
  so every player sees the same and the meteor wore its colour: `meteorLayouts`) shoots up out of the crater a prism at a time, stretched as it rises, sparkles, a shine
  climbing its facets, is jolted by blows, the struck prism flashing and rocking back, throws prisms off tumbling from
  its edge in at each step with its
  coins and Gems spilling to the miner (`CoinsController.Throw`), shatters mined out with its bonus fountaining; over its
  fuse it shines brighter on a faster beat, then over its last 2 s flashes white and shakes with its burst warned on the
  floor (the hitbox). **No opening banner**: its own panel (`HudController/MeteorPanel`, from
  `EventsController.Meteor.Bar`, built by `EventPanel` as the hunt's is) stands in the banners' place the whole shower:
  the meteor streaking in, a crystal for each the shower brings (a silhouette in the sky, punched in lit as it comes up,
  beating faster over its fuse drawn under it, a gold check when mined out, burnt red when it bursts), INCOMING
  (punched, and the panel dropped, at every landing) and GOLD MINED (this player's, rolled up at each pay). At the end
  it stamps ALL MINED! or SHOWER OVER and leaves, and the closing banner (`MeteorDone` with its Gold counted,
  `MeteorNone`) lands where it stood.
  `MeteorStarted` carries how far it has gone (meteors down, crystals mined and burst) for a player who comes in, and a
  crystal that finds no room to come down is taken off the count. Its cues under `Sounds.Events` (`MeteorWarn`, `MeteorFall`, `MeteorLand`, `CrystalGrow`, `CrystalHit` (its
  data's), `CrystalStep`, `CrystalMined`, `CrystalFuse`, `CrystalBurst`, `CrystalFizzle`, `CrystalTooFar`) are silent
  until a sound round ships them.

**The Gem Drill** (`EventsService/Kinds/Drill.luau`, PlanEvents.md section 6 item 18, built 2026-12-11 from the user's
pick of the new events: a drill to defend, its model uploaded the same day, Models.md 84):

- **When**: one of the kinds `startNext` draws (never twice in a row), from its `FIRST_ROUND` (5). Console: `event
  drill` (`EventsService.Start`).
- **Never with the upgrade pod**, as no event is (UpgradesService, "Owed and called"): a pod's dome over it kept
  every monster off it (a free jackpot), and a squad could not both guard it and pick. No hand is lost, the pod just
  comes later. Its spot is also never in or beside a dome (`domes`).
- **Its size**: drawn 11 / 8 times its file (`Shared/Utils/drillTune`'s `SCALE`, 2026-12-12: "too tiny"), so 20
  studs tall and 9 across its skid; its file is painted at 11 a stud for the game's 8 as drawn (Models.md 90). Every
  size either side works with is the file's times `SCALE` (the server's `Tune`, `gemDrillPieces`' `Size`, the show's
  and its effects' lengths), but `HALF`, set to the nav's cells.
- **It is a ward, not a body** (`DefenseService.HoldWard` / `PlaceWard`, as the Gargoyle's statues are): no enemy, no
  slot out of the cap, no Highlight. Its spot is held from its call (`WardSpot`: a flat plinth of whole nav cells,
  `HALF` 5: the nodes to 5 studs out each way blocked, so the biters' ring stands just off its skid, and its braced
  legs' 7-stud outline clear of every other ward), on a random nav node anywhere on the map (200 drawn), 12.4 studs
  from every player, on floor some player's field reaches, nothing of the map inside its outline 12.4 studs up
  (`mapRoom`), turned a quarter turn at a time toward the nearest
  player. It lands 2.6 s after its gold zone (`Events.DrillFalling`; a gift's warning, its landing hurts nobody) and
  throws the monsters within 19 studs out and up (`Toss`, `Push`).
- **Its noise draws the crowd** (`DefenseService.SetPull`, 0.2): `enemiesUpdate` weighs its path cost to a barricade by
  the barricade's pull against its cost to a player (`TTick.BarricadePulls`, 1 a plain wall), so a monster about five
  times as far from it as from a player still goes to bite it (it lands anywhere on the map). Bites and blasts on it go through `OnBitten` as on any ward.
- **Its dig** (`Events.DrillLanded`, then `DrillProgress` at most ten times a second while its pace or health changes):
  it braces 2.4 s, then digs 42 s unbitten; bitten in the last 0.9 s it is jammed, digging at 40% of its pace. Its
  health is 800 times the wave's damage scale (about a hundred bites of a Basic), half again for each player past the
  first. Broken, it ends (`DrillEnded` 1) with what it paid kept.
- **Its pay**: the Gold Zombie's jackpot for the wave and party (`RoundCore.GetTreasurePot`) and 60% of a Gem Zombie's
  in Gems, over four veins evenly down its dig: the first three 20% each, the last (its jackpot) 40%. Every vein pays
  every player in the run their even part at once (`Events.DrillVein`, credited), defending being the party's work, not
  one player's. `event clear` recalls it (`DrillEnded` 2) with what it paid kept.
- **The client** (`EventsController.Drill` feeds `Client/Utils/gemDrillShow`, which draws it; the drill is
  `gemDrillPieces`, a copy of `ReplicatedStorage.Models.Events.GemDrill` (Studio-owned in the Game place, preloaded by
  the loading screen) on one anchored heart, its legs, head, string and flywheels on Motor6D `Transform`, its lights
  its meshes' appearances; its own effects `gemDrillFx`; the zone, fall, crater and lift-off are the pod's and the
  meteor's; VFX.md 90, filmed by `Assets/effects/gemdrill/preview.sh`): its fall from orbit, its bit glowing from it,
  and landing; its legs swinging down corner to opposite corner and stomping in; its beacon and motor coming on;
  breaking the ground; digging (its string spinning, its head riding down its columns as deep as it has dug, its
  flywheels turning, its bit's flutes heating as they grind, the next vein's cells filling on every tank, a judder,
  dirt fanned out round its skid, a puff out of a stack and a shudder of the head on each chug, glints out of the hole,
  its motor's loop rising with its spin); a bite's white flash (the yellow paint's glow), sparks and clank; JAMMED!
  over it as a jam starts, slower, juddering harder and its bit white hot; black smoke from 60% of its health and a red
  blinking alarm with a tick under 35%; a vein's flash, geyser of gems out of its hole, its cells lit on all four
  tanks, its head kicked up its columns, and the Gold and Gems thrown to every player; its jackpot in gold; done or
  recalled its head winds back up, it folds its legs and lifts off on its fire; broken it blows apart in the meteor's
  blast, its legs, head, string, flywheels and beacon thrown, its charred husk knocked over, smoking, sinking into its
  crater. While it digs a guarded thing's health bar (`HealthBar`), painted as the drill (its navy steel, its paint's gold souring to
its alarm red: `HealthBar.TLook`), stands over its crown, easing in and out (`DrillPanel.Overhead`, through
`Overhead.Over`'s ShownAt / HiddenAt, off `gemDrillShow.Bar.Heart`); players walk round its collider, shots pass it. Its own panel
  (`HudController/DrillPanel`, built by `EventPanel`): the depth bar with a gem for each vein, punched in as it is
  struck (the last gold), the health bar under it in the same paint (`HealthBar.Draw`: ten cells, the bite left
white, chips off its cut, chased by `BarJuice` in `syncDrill`), JAMMED! blinking by its name,
  GEMS and GOLD rolled up; at the end JACKPOT!, DRILL DESTROYED or DRILL RECALLED, and the closing banner (`DrillDone`,
  `DrillBroken`, `DrillNone`, `DrillGone`) lands where it stood. Its cues are borrowed (the pod's, the shower's, the
  hunt's, the treasure bodies', a brick impact, the rocket's blast) until a sound round gives it its own.

**The Hot Potato** (`EventsService/Kinds/Potato.luau`, PlanEvents.md section 6 item 19, built 2026-12-11 from the user's
pick of the new events, a prototype of Parts for its bomb):

- **When**: one of the kinds `startNext` draws, from its `FIRST_ROUND` (5), **only with two or more players standing**
  (`Start` refuses otherwise and the next frame draws again). Its `Group` is `"Picked"`, shared by the four events
  picked on 2026-12-11, so none of them comes right after another. Console: `event potato`.
- **The bomb** falls onto a random standing player 1.6 s after it is let go (`Events.PotatoStarted`: its holder, when
  it lands, when it goes off, its passes, its reach) and goes off 15 to 25 s after landing, the moment told only to the
  clients drawing its beeps (they quicken toward it, so it is felt, never read). Its first holder down before it lands:
  it falls onto the nearest one standing instead.
- **A pass**: its holder's root within 4.5 studs (flat, 5 up or down) of a standing teammate's passes it to the nearest
  (`Events.PotatoPassed`), never back to whoever gave it for 1 s, and never on within 0.3 s of getting it (its hop).
  A holder who goes down or leaves throws it to the nearest one standing (a hop: no pass counted).
- **The blast**, over its holder's feet: told first (`Events.PotatoBlast`, so every client's blast is up before the
  kills it throws arrive, `blasts.Add`), then every monster within 18 studs (flat, 8 up or down; never an event's body
  or a boss) killed by nobody with a blow past its health (each blown apart), the ones within 8 more thrown out and up,
  then **its holder downed** (`CharacterService.Kill`, no source: no boss finishes them; they stand again at the wave's
  end as any downed player does) **unless they are the last one up** (spared: a wipe on a joke would end the match).
- **Its pay**: the Gold its kills are worth (`RoundCore.GetKillGold`, a cursed body's nothing) split evenly over the
  whole party, what rounding leaves to its holder (a kill by nobody pays no killer: `RoundService` pays only a
  killer); its holder's **SACRIFICE** prize in Gems, paid while down: half a Gem Zombie's pot for one player of the
  wave, up to one and a half with its first 30 kills (carried into the crowd, it is worth dying for). Spared, no
  prize. `event clear` defuses it (`PotatoEnded` 2): nothing goes off.
- **The client** (`EventsController.Potato` feeds `Client/Utils/potatoShow`, which draws it; the bomb is `potatoPieces`,
  the uploaded model on one Heart (Models.md 89), its own effects `potatoFx`, its blast the meteor's landing and the
  slam's shockwave; VFX.md 91, filmed by `Assets/effects/hotpotato/preview.sh`): its fall tumbling and smoking onto a
  head with a bonk; riding the head on a Motor6D off its holder's root (its pose the joint's `Transform`, in the root's
  own space: bobbing, trailing a run a few tenths of a stud, leaning into it); its beeps (every 0.11 of the seconds
  left, 0.075 to 0.9 s apart: the belt lit, a swell, a red square ring and pixels, the cue higher as its end nears);
  heating red over its last 6 s, shaking and spinning faster, white-hot over its last 1.5 s with its blast's reach
  warned on the floor under its holder, moving with them; a pass's puff, its arc spinning and streaking to the next head
  and a bonk (YOU HAVE IT! over this player's head, PASSED! over the giver's); its blast (the meteor's fire, smoke, rock
  and crater, a white flash, rays, embers, the slam's square shockwave out to its reach, a shake and lens punch by
  distance, SACRIFICE! or SPARED!, the Gold and Gems thrown out of it); defused, its spark snuffed in a puff and the
  bomb dropped off the head, cooling and bouncing, gone in a puff. Its fuse whips on a spring off the bomb's own
  acceleration and spin, its spark twirls and crackles, its two belts of lamps run by turns over its last 1.5 s. Its
  panel (`HudController/PotatoPanel`, built by `EventPanel`, synced by `PotatoPanel.Sync`): who holds it (YOU HAVE IT!
  PASS IT! in red for its holder), a fuse strip flashing on every beep and warming with its heat, the glyph thumping and
  the face flashing red harder as it heats, PASSES punched in and KILLED rolled up at the blast; at the end BOOM!,
  SPARED! or DEFUSED, and the closing banner (`PotatoSacrifice` with its holder's Gems, `PotatoBoom` / `PotatoSpared`
  with the kills, `PotatoDefused`) lands where it stood. Its mark over the bomb (`PotatoPanel.Marker`, through
  `Overhead.Over`): the bomb thumping with its beeps over its holder's name, through walls, for everybody but its
  holder. Its holder's screen edge throbs red on each beep (HudController's vignette). Its cues under `Sounds.Events`
  (`PotatoStart` flat, `PotatoFall`, `PotatoBonk`, `PotatoCatch`, `PotatoBeep`, `PotatoPass`, `PotatoWarn`,
  `PotatoBlast`, `PotatoFizzle`, `PotatoPoof`, the looped `PotatoFuse` on its spark; `Assets/sounds/Review/Potato`).
  The fall, a pass and the warning ride the bomb (the warning built to land on the blast); the fuse's Volume and speed
  follow its heat (`FUSE_QUIET`, `FUSE_RISE`), and a defuse cuts it.

**The Boulder Run** (`EventsService/Kinds/Boulder.luau`, PlanEvents.md section 6 item 20, built 2026-12-11 from the
user's pick of the new events; its boulder the uploaded model since the same day, Models.md 87):

- **When**: one of the kinds `startNext` draws (group `Picked`, never right after another of the four picked that day),
  from its `FIRST_ROUND` (5). Console: `event boulder`.
- **Where**: a random standing player is its first target; it heaves up on open floor (every way round the node
  walkable) that player walks 34 to 70 studs to, 20 studs from every player (`pickSpot`, 300 nodes drawn). It rises
  2.4 s (`Events.BoulderRise`), rolls 30 s, cracks 1.8 s and bursts. It adds no body: nothing of it counts against the
  cap or carries a Highlight.
- **Its rolling** (`Shared/Core/BoulderRunCore`, `tools/lune/boulder.luau` runs it against a player in the open and
  round walls, `tools/lune/boulder_map.luau` runs the real kind on the Baseplate from a saved Game place and reports
  every second it stands; redesigned 2026-12-12, the user's: "too easy, you just go around the boulder ... make the boulder don't
  have the problem of the turns, but instead the player needs to make it slam into walls or props"): it sets off at 13
  studs a second and builds 10 a second up to 44 (a player walks 22), and **a turn costs it nothing**; its heading turns
  at most 3.4 rad a second slow and 0.5 at full speed (an arc 88 studs round), so a player stepping aside 0.55 to 0.9 s
  before it arrives (24 to 40 studs) is clear of it (0.7 s at its biggest), and only once its prey is more than 2 rad off its way
  does it drift round (braking 2.5 a second, exp, so it turns tighter) to charge again. In the open it runs a player
  over every few seconds; walls are the escape. It steers down its target's flowfield (`NavService.CharacterFields`) up
  to 12 nodes ahead, aimed at the farthest it rolls to in a straight line (string-pulled), and straight at their feet
  (0.25 s ahead of their run) when they are within 40 studs on its floor with a clear line. It rolls on nav floor only
  (`StepTarget`, a ward's node a wall), and **what it strikes is felt at its edge** (`Contact`: 0.95 of its radius
  ahead and 0.55 rad either side, each judged by rolling out to it from its middle a step at a time, so a stair is never
  a wall however far its edge reaches; the wall's face read off the floor round the point; a wall a side probe only
  grazes, its face along its way, is rolled past, never struck), or **a post**, a tree's trunk or a crane's mast
  (the map's `Posts`, no part of the grid: `PostContact` strikes it as round, asked before `Contact`; the user's,
  2026-12-17, "too difficult ... there are no obstacles in the map"): struck at 20 studs a second or
  more into it and at least 0.55 square on (`Strike`), **it slams** (`Events.BoulderSlam`): stunned 1.8 s, 3.2 at full
  speed square on, thrown back off the wall at 10 braking 6 a second, hurting nobody, then waking at 13 and **enraged 4
  s** (no wall stuns it: a player baiting it at one wall kept it stunned 20 s of 30 in the sim), and every monster
  within 1.6 of its radius round the point struck is flattened. Short of a slam it **grinds** along the wall
  (`Grind`: the way into it taken out of its heading, 0.55 of its speed kept struck square on), `Events.BoulderBump`
  past 10 studs a second, at most every 0.2 s; a passage narrower than it is squeezed through at 15 at most, its middle slid along a corner
  it cannot roll past; hunting and never 3 studs from where it was 0.75 s before, it feels walls only round its middle
  for 1 s and squeezes on (the Baseplate's terraces, crates and pit stood it for good before, 2026-12-12); a ledge is
  fallen off.
- **What it does**: every monster it or its smoke touches (`BoulderRunCore.Reach` past its radius: half a
  body, and the smoke it gathers with speed, none at 13 studs a second to 2 at 44, drawn as thick as it deals by
  `boulderRunFx.Skirt`; at its height; never a boss, a prop or a treasure)
  is killed in its current target's name (`EnemiesService.KillMultiple`: their kill and Gold, never an overkill),
  never slowing it (a crowd that did kept it under a player's speed in a playtest); `Events.BoulderSquash` goes ahead
  of the kills so each client throws the bodies away from it whole (`launches.Landed`). Every 3 flattened it grows a
  step, 9 at most: radius 4.5 up by 0.45 a step. A standing player under it (radius and 0.8) loses 45% of their max health, never their last
  point (`CharacterService.Damage`), and is thrown along its way and out from its line (`Bosses.Knocked`), once every
  4 s each; it keeps 80% of its speed, and its own target run over, it rolls on with nobody for 3 s (at 1.6 and 1.6 a
  playtest's lone player was run over every 2 to 3 s, pinned at their last points).
- **Who it hunts** (`Events.BoulderTarget`): the standing player nearest it by path but the one it hunts (or just ran
  over), them again with nobody else; again every 8 s, when its target falls or walks 70 studs ahead of it, never
  sooner than 2.5 s after it picked nor while it is stunned. Its kills pay whoever it hunts (the last it hunted while it coasts).
- **Its pay**: burst, every player in the run gets their even part of the Gold Zombie's jackpot and 60% of a Gem
  Zombie's for the wave and party (`RoundCore.GetTreasurePot`), 35% of it at size 0 and all of it at its biggest
  (`Events.BoulderEnded` 0, credited). `event clear` crumbles it, paying nothing more
  (`BoulderEnded` 1). Its position goes to everybody 20 times a second while it rolls (`Events.BoulderMove`,
  unreliable, its feet and velocity).
- **The client** (`EventsController.Boulder` feeds `Client/Utils/boulderRunShow`, which draws it; the boulder is
  `boulderRunPieces`, a copy of `ReplicatedStorage.Models.Events.BoulderRun` moved by the generated
  `boulderRunShape`; its own effects `boulderRunFx`; the thrown stones
  are `meteorFx.ThrowPlate`'s, its burst's geyser `gemDrillFx.Vein`'s; VFX.md 92, filmed by
  `Assets/effects/boulderrun/preview.sh`): the floor trembling and breaking open in a ring of slabs where it heaves
  up, its eyes coming on and its mouth roaring; rolling as the server streams it (carried on 0.25 s at most and eased
  in), its rock turned about the axis across its way as far as it rolled, under a face that is not part of the rock
  (slid over its front the way it rolls, its eyes looking at who it hunts, squinting on a skid, startled on a new
  target, its mouth opening on a squash and a roar); its molten core glowing through its stones hotter the faster it
  goes, white-hot as it cracks; dust and chips off the floor, stud bricks of stone kicked up behind it, embers at
  speed; a spray of dust and grit off its outer side on a hard turn; a puff, grit and crumbs at its front and SQUASH
  xN over it as it flattens three or more; rock pulled in to its skin and a pop as it grows (BIGGER!, MAX SIZE!); a
  crash of grit, sparks and chunks on a wall or a player (SQUASHED!, the victim's screen shaken hard); a slam (held
  0.09 s on the blow, a crash off the wall, the wall's stone thrown back, the floor at its foot broken open, its face
  knocked round to look out, CRASH! then STUNNED!), stunned (swaying, its eyes rolling, its jaw hanging, its heart gone
  cold, golden pixels circling over it), waking 0.75 s before its end (the pixels shaken off, a roar, turned on its
  prey, its rock spun in place throwing dust off its heel) and launching, red-eyed and hot while enraged; a mark of
  glowing bricks bobbing over its target, RUN! over this player as it turns to them; the ground shaking near it at
  speed; at its end it shakes white-hot, smoking, mouth wide, and bursts: its stones thrown, the drill's jackpot
  geyser of gems and gold out of its heart, every player's Gold and Gems thrown to them. Its panel
  (`HudController/BoulderPanel`, built by `EventPanel`, synced by `BoulderPanel.Sync`): who it hunts (IT'S AFTER YOU!
  RUN! in red, throbbing, the face flashing red as it turns to this player; IT'S STUNNED! in gold, flashed gold, while a
  slam has it), the seconds before it cracks, its size
  steps lit one by one (the last gold), FLATTENED rolled up and SIZE; at the end IT BURST! or IT CRUMBLED, and the
  closing banner (`BoulderBurst` with this player's Gems, `BoulderCrumbled`) lands where it stood. Its cues under
  `Sounds.Events` (`Review/BoulderRun`, shipped 2026-12-12): `BoulderStart` flat, `BoulderRumble`, `BoulderRise`,
  `BoulderRoar`, the looped `BoulderRoll` (louder and higher with its speed, lower the bigger it is), `BoulderSkid`,
  `BoulderGrow`, `BoulderTarget`, `BoulderHit`, `BoulderBump`, `BoulderCrack` (cut to end on the burst, started late
  for a player who comes in on a crack), `BoulderBurst`, `BoulderCrumble`. A squash has no cue of its own: the kills'
  sounds voice it (the user's call). Its slam and stun (`Review/BoulderSlam`, shipped 2026-12-12): `BoulderSlam` at
  the point struck, the looped `BoulderDizzy` over its head from STUNNED! (faded over 0.25 s as it wakes or cracks),
  `BoulderRev` at the wake (built to peak on the launch), `BoulderLaunch` at the launch; a cue missing from the bank
  falls back to its stand-in (the bump under the hit, the roar, the skid).

**GOOBER's loaners** (`LoanerService`, `Shared/Core/LoanerCore`, `GlobalShared/Utils/lentGuns`, `LoanerController`; PlanLoaner.md,
2026-12-28): on wave 3 and every 5 after, every standing player has a capsule come down by them with a weapon that is not theirs,
about three times theirs for 15 seconds.

- **In hand over the ladder** (`WeaponService.Lend` / `TakeBack`): the ladder goes on underneath. A step, a pad's weapon or a run level
  bought meanwhile goes through at once (`handOver` tells the client of the step with the loan still the gun, so it is celebrated),
  the loan is set against it (`Relend`) and it is what comes back. `HeldGun` and `OwnGun` are always the player's own. Dry, it is in
  hand for `DRY_SECONDS` firing nothing (`Empty`). A fall ends it, a revive arms their own, the console's `Equip` ends it.
- **What a loan makes of its weapon** is `lentGuns` on both sides: its passives shape it with the worn ones (`passives.Shape`,
  `wornEquipment.Shape`), its Fire Rate is added where the rate is read (WeaponService's `Fire`, `WeaponController.GetFireRateBonus`), its
  damage is the server's alone and holds the level of the gun it stands in for. A swing's aim looks as far as the loan makes it reach
  (`WeaponController`'s `reachOf`).
- **What comes is picked ahead** and told (`Loaners.Next`): never one of their ladder, one had this run (kept by UserId for who comes back)
  or a squad mate's; Epic and up only (`LoanerCore.IsLent`), one they do not own in the lobby first, all of them had: from the start again. Looked at again four times a second: bought since, it is picked again.
- **When**: 1 s after their wave opened with half of it left (`openedWave`, `RoundService.WaveLeft`: a skipped wave counts while its monsters stand),
  else the next wave; not on a boss's wave, 3 s after a boss, a rest or a scene. An event and the pod come beside it, neither waiting; a Siege's gunner gets
  theirs off the turret (`late`). While any is out the boss waits (`HoldBossArrival(isHeld, "Loaner")`), and a rest (`EventsService.HoldForLoaner`). With
  nobody left to shoot and the boss waiting for them alone they run dry at once. The next two waves cleared are followed with no countdown
  (`RoundService.Rush`, `LoanerCore.RUSHED_WAVES`): wave 3 is 8 monsters, and a charge over an empty map is no gift.
- **Where**: 7 to 9 studs ahead of where they look, else round them, on level walked floor with room and in sight
  (`tools/lune/loaners_floor.luau` on a real map). The landing throws the crowd back `PUSH_REACH` studs, unhurt.
- `Loaner: <weapon>` is noted in the player's visit (VisitsService), to see later whether they keep players.

**The weapon pads** (`WeaponPadService`, `Shared/Core/WeaponPadCore`, `WeaponPadController` and
`Client/Utils/weaponPadShow`; built 2026-12-15, PlanMonetization.md section 6): a plate on the floor that sells a player a
last-tier weapon for this run alone, for Robux.

- **What is offered is each player's own**, worked out by the server (`WeaponPadCore.Offers`): dearer in the lobby and
  stronger as measured (`POWER`, the offer at the top loadout level it comes at against theirs at its own level) than
  the weapon their ladder ends on (`WeaponService.TopGun`), and not owned; the
  cheapest first, the next one every 5 waves it is not bought (`OfferAt`), starting over from a purchase. Nothing to
  offer: no pads. `tools/lune/pads.luau` prints every case and fails on an owned or weaker offer.
- **Where**: the server finds up to 12 points once the squad is out of its pods: the first 12 to 24 studs ahead of where
  it looks, the others one every 0.1 s anywhere walkable at least 45 apart, each on level floor (`Utils/levelFloor`, the
  chests' too) with room over it. They go to each player with their offer (`WeaponPads.Offer`, Meta network). **A player
  has one pad, at the point nearest them**: their client moves it (the same pad sinks and
  comes up at the other, never a new one built) once another is 14
  studs nearer, no sooner than 2.5 s after it came up, and never while its prompt is held or its purchase open.
- **Buying is a prompt** (BUY over its Robux, the weapon at its far end, `WeaponPadCore.PROMPT`, drawn by `PromptController`): from 9 studs, held
  0.6 s, the pad's three levels lighting with the hold and its deck dropping as it is through; then it asks (`WeaponPads.Ask`), its lights
  staying on while the dialog is open. It was standing on the plate first; the user: "I want it to be activated with a
  prompt, not by the player being inside of the pad". The server checks the body is by a point, keeps which
  weapon the purchase is for (`picks`: the pad may climb before it is paid) and opens Roblox's dialog. One product at one
  price sells them all (`WeaponPadCore.PRODUCT`); `MatchService` registers it, and a receipt gives the weapon
  kept, or what the pad offers now for one left from another server; with nothing better left it is not charged.
- **The plate** is `ReplicatedStorage.Models.Events.WeaponPad` (Models.md section 107), drawn by each client for itself;
  an unseen block on this client alone lets its own player's feet step onto the deck. **The weapon is the size it
  is held at** (`GlobalClient/Utils/heldSize`, the armoury's too, times the body's own size).
- **The weapon for the run** (`WeaponService.GiveForRun`): the last step of the player's ladder, climbed to at once, so
  the HUD's card, a revive and every client's fetching follow as for any step; kept by UserId, so it survives leaving
  and coming back; gone with `ResetRun`. Never written to the profile.
- Console: `pad climb`, `pad buy`.

**Run weapon levels** (`GunsCore.RunLevelPrice`, `WeaponService`'s `buyLevel`, `WeaponRunController.Offer` / `Held`;
Balance.md section 9, "The Gold past the ladder"): past the ladder's top the same weapon card and key sell DAMAGE
+10% of the gun in hand for the run, each dearer; from the second on the card reads the damage before and after
(`TLadderStep.Change`, a second row). A level multiplies the gun's level scale (`levelScaleOf`, which only
the server reads, so nothing is drawn differently) and drops the player's kept shapes (`passives.Reshape`); the owner
hears the count (`Weapons.Leveled`, 0 as a run starts over) and the card's buy show plays as for a step
(`WeaponRunController.BoughtAt`). Kept by Player like the steps: gone on leaving, with `ResetRun`, never saved.

**The trader robot's stall** (`StallService`, `Shared/Core/StallCore`, `StallController` with its `Pieces`, `Goods`,
`Rig`, `Robot`, `ChestShow` and `Clips`; built 2026-12-18, PlanMonetization.md section 8, the robot's and the chest's
clips wired the same day; played in a Game place playtest by probe on Fossil Dig, not yet by a person; no sounds of its
own yet): GOOBER's shop at every rest after a boss.

- **When and where**: `RestService` opens it as the rest starts and closes it as the rest ends (the rest is then
  `StallCore.Tune.REST_SECONDS`, 90, against 45 without it; `Systems` switch `Stall`). A map places it by hand: its
  `Stall` folder (TraderRobot, Counter, CardStand, AbilityStand, Shredder, MythicChest, ChestHole, optional SellRing;
  each pivot its foot's middle, its front along LookVector; Fossil Dig's from `tools/maps/dress/FossilDig.stall.json`)
  is taken out of the map by `arenaMap.Place` before the bake, and only the pivots are kept (`arenaMap.StallPieces`). A map
  that places none gets it on open level floor 24 to 48 studs from the squad, its front toward them, clear of the pods
  (`StallCore.PiecesAt`: the user's layout as fixed on Fossil Dig, the side stands 0.3 past the counter's ends splaying 12 degrees out, the shredder in line with the robot). Its floor is held (`mapRoom`) while it stands, so nothing lands in it or beside
  it: each piece's round reach and 10 studs more, the shoppers' floor inside the horseshoe, and the chest's prompt's
  reach (a rest's pod looks out to 60 studs from its player for room, so one standing in the shop gets theirs outside).
- **Nothing shows before it is in**: the stall's models (`Models.Stall`, `Models.StallGoods`), both rigs' clips and the
  face's pictures are fetched once with the run (`warmAssets.Set`, staged as a boss's models are), and this rest's relic
  and ability models as it opens; the stall stands up once all of it is in, or 8 s after the rest opened whatever is
  still coming (`WARM_WAIT`). It is built over some frames, a good a frame (`buildSlice`: whole in one, its 3,600
  instances froze a phone for 655 ms), GOOBER parked out of sight until the last.
- **GOOBER on its clips** (`Robot`, Animations.md 65): the robot is a rig of rigid parts (`Rig`: an anchored Heart, a Motor6D
  a joint from each part's `Joint`, an Animator), its 15 uploaded clips run on the stall's own clock (each track held at
  speed 0, its TimePosition written: a paused match holds it) and their events and face moods come from `Clips` (written
  by `Assets/models/TraderRobot/anim/game_clips.py` from the clips' `clips.json` and `ids.json`: run it after an upload).
  It arrives (Arrive: down out of the sky, shock ring, downwash at Stop), conducts its stands up (Setup: each stand
  rises on its beat with the pod's dust and power flash), and stocks the stall (Stock: every Take puts a good in the
  pinch, `PinchL` / `PinchR`, grown as it comes out of the jacket, every Set lays it on its pad; the die flicked up off
  its thumb, the cards and abilities drawn as a fan and thrown to the side stands). Then it welcomes the squad and the
  chest comes up. A busy act (Arrive, Setup, Stock, Reroll) is never cut, a second waits; a reaction (SnapLeft / SnapRight
  setting a good down again after a buy with stock left, Sold or Thanks at the last copy, Shrug at a refusal, Sad as a
  relic is shredded, Wow at the Mythic Chest bought) cuts the idle or another reaction and is let go while a busy act
  plays (the good is dropped on from over its pad instead). It welcomes a player the first time they reach its counter,
  and idles with a fidget now and then (Welcome, or its SixSeven). Its blue thruster is the house fire repainted,
  burning harder the faster its bell climbs or brakes. **It is never at its stall before it lands** (2026-12-20): a rig's
  first clip is not blended (`Rig.Play`: the blend slid it from its rest pose, at the stall, up to where Arrive falls
  from), and `Robot`'s `place` holds its Heart 70 studs up until the Animator has posed it. **It leaves as the pods do**:
  past the end of Leave (70 studs up) it climbs on for 0.6 s at the clip's own speed, then goes by `skyExit`
  (`NewAround`, as its model's box reaches down to its Heart); Leave is its last act, so it never idles back at the stall
  while the chest or the goods pack up. Its face is `GooberFace` on its Screen (the sheets
  uploaded by `Assets/models/TraderRobot/face/upload_face.py`), booted as it stops over the floor, and the face's sign flies beside its head as 16 Neon cubes (`GooberFace`'s `SignPose`, `Pieces.DrawSign`).
- **The goods**: six relics on the counter (three either side of the dice), four upgrades on the card stand and
  four one-use abilities on the ability stand (other classes' first). An upgrade and an ability each stand in the
  stall's vase (`ReplicatedStorage.Models.StallGoods`: `Vase`, `Glass`, `Light`, the `Cap` that comes off and its `Jewel`, and each upgrade's passive; an
  ability's scene is `Models.AbilityGoods`), its glass, light and jewel tinted (`SurfaceAppearance.Color`) by the upgrade's
  rarity or the ability's class's; on its pad the vase stands still and only what is in it turns. Made by
  `Assets/models/TraderRobot/goods/`: `goods.py`, `export_goods.py`, the Witch's `to_fbx.py` (TO_FBX_EXPORT at
  `export_vases/`), `upload_goods.py --go`, `tools/uimatt/strip.py`, `build_goods.luau`, `put_goods.py`;
  `preview_stall.luau` stands them all for ror. Every player sees the same goods and buys their
  own copies, two of each a rest; the dice give one player a new counter of their own (three rolls a rest, each twice
  the last): GOOBER sweeps the counter (Reroll: the old relics knocked off to the sides) and deals the new ones as it
  stocked them. Prices are waves of one player's Gold at the rest's wave (`ChestsCore.WaveGold`): a relic by its rarity
  at a chest's price for it (both climb past wave 40, `ChestsCore.RelicClimb`), a card by its rarity, an ability by the charge; a
  relic sells back for half of its price without that climb. Worked out on
  both sides from the wave the server sends: only what stands on the stands goes over the wire (`Stall`, Meta network).
- **Prices over the goods**, as Survive a Million Monkeys' shop: each good's price in the world's lettering (WorldWords,
  the coin before it) on a BillboardGui over its top once it lands and while the camera is within 60 studs (`Goods`),
  sized in the world as SAMM's are (letters 0.8 studs, nearer bigger, kept between 0.45 and 1.3 of 36 px:
  `StallController`'s `stepPrices`). The pads stand 3 studs apart, so a price whose box would cover a nearer one's on the
  screen (the side stands seen from aside) is put away until it is clear again. Each pad's plate (the stands' `Tag<pad>`, hinged at its foot) stands up
  (28 degrees back) as its price comes on and lies down at SOLD OUT and as the stall packs up; only its hinge Weld's C1
  is written, in half degree steps; the good's name is lettered on it (WorldWords, in its rarity's colour). A price is
  drawn in the world, never over it (`AlwaysOnTop` off: the chest's showed through GOOBER). Studio's screen capture draws
  no BillboardGui: judge these in a played view. A prompt plate and a world tip take no mouse wheel (the plate is a
  button only under a finger), so the camera zooms over them.
- **One BUY prompt for the stall** (ROLL on the dice), as SAMM's: on the good the crosshair is nearest of those within 8
  studs of the body (flat; each stud off the body a degree, the one it is on sticks), on an anchor that glides from good to good, its words
  changing in place (`WorldPrompt` follows a prompt's ActionText and ObjectText, `TPlacement.MinWords` holding the plate
  at the widest name).
- **What a good is** (the user's pick of four, 2026-12-18, `tools/uimatt/StallTip.story.luau`): its prompt up, the
  HUD's relic tip stands over the good where its price stood (`HudController/Relics.NearTip`, never up under the wave
  plate and PAUSE), and the good's price moves onto the BUY plate's far end (`WorldPrompt.SetPrice`, room kept by
  `TPlacement.PriceRoom`; its own over the good steps away meanwhile, `Goods`' `IsPicked`). The Mythic Chest does the
  same with its Robux price. Written through `Utils/nearTip`, which the rest's choices at the pod write too. It says its name, its rarity's tag (an ability: ONE USE in its class's
  colour; the dice: REROLL), what it does with the copy bought counted, its stock and the copies the player has. It grows
  in from 0.6 over 0.3 s and goes over 0.2 s; from one good to the next it glides across with the BUY plate, its words
  dipping and coming back and its height eased. The Mythic Chest's tells what it holds and its odds.
- **Buying** is a held prompt (F, a pad's L3) on each good: refused on the client with a word, a shake, GOOBER's shrug and
  the HUD's Gold packs beckoning (`HudController.DenyGold`), else asked; the server checks the body is by the good, its
  stock, that the player can hold one more, and the Gold. A relic rises out of its pad in its own light
  (`RelicsService.Grant` from the pad, relicShow); a card (`UpgradesService.GrantCard`) and an ability (`AbilityService.GiveCharge`)
  come out of their vase, which stays on its pad.
- **A vase opens for its buyer** (the user's, 2026-12-23; VFX.md 119): `StallController/Vases` over `Client/Utils/vaseOpen`, which draws a vase
  from its first buy on (`Goods.Open`; `Goods.Leave` takes it back as it stands). A passive goes into the body 1.04 s after the buy, an ability is let
  go at 0.74 for the hotbar and in its slot at 1.29. The jar fills again on GOOBER's snap by the vase's own clock, so it does whether he is free or
  not; a second buy waits for the first one's cap (`Orders`), and the BUY prompt is off until it is shut. **An ability's hotbar copy is held by
  `AbilityController.Arrival`** (its `Charges` comes just before `Bought`) and let go with its model's size, so its picture starts as big as the model
  stood (`Charges.FromSize`) and the model waits for the HUD's next step (`UiClock.HasStepped`: a phone's HUD draws 24 times a second). Bought by
  somebody else, it is the pod's orb: each player's vases are their own. A stall that closes hands over whatever was still in the air.
- **The bought abilities' row** (the user's, 2026-12-19: a slot an ability, never different ones stacked in one, and
  copies of the same one stacked in its slot with an `xN` tag; `AbilitiesCore.CHARGED_SLOT` on, `HudController/Charges`):
  **three different abilities at most** (`MOST_CHARGES`, the user's, 2026-12-26; nine before), `MOST_COPIES` (99) on a
  stack, any class's abilities at the buyer's own level of them, in the order bought, each copy cast once, free and with
  no cooldown but a 0.6 s gap, on its slot's own keybind (`UseCharge` to `UseChargeThree`: 1 to 3; a pad's RB casts the
  first, so R2 keeps firing) or a tap. Room is `AbilitiesCore.HasRoomFor` on both sides (the stall's ABILITIES FULL, the
  chest's pick). A stack's last copy cast closes the gap, so the slots after it move a key down; the row stays centred.
  **The gun has no slot** (it is seen in hand and nothing is ever equipped): a bought one flies to the hands
  (`state.Weapon.HandAt`). On the wire slot `CHARGED_SLOT + i - 1` casts the i-th, and the client waits
  for the server's `Charges` after a cast before its next (one second at most), so an index always names the slot it saw.
  Never empowered by an ultimate. A press of any of them while the last one's cast is out is its kind's (Recast), and
  `Wants` (the Ghost Axe's slam) reaches it as a slot's does. Gone with the run.
- **Selling**: the shredder stands well out past the opening (29 studs from the stall's middle; Fossil Dig's moved with
  it). Stepping into its ring with relics opens the squad screen by itself and stepping out shuts it again (no prompt;
  `HudController.SetSellCorner`), its relic tip's DROP reading SELL and its price (gold). The ring is 4.8 studs round
  (`SELL_RING`, both sides), its middle 7.8 in front of the shredder (`RING_OUT`), and comes up with the shredder; every
  stand sinks as deep as it is tall (`Pieces`' `depthOf`: the shredder's rim once showed on the floor all rest). A copy
  sold goes in that order, on `StallCore.Tune`'s `SELL_THROW`, `SELL_SHRED` and `SELL_POUR`: thrown onto the hopper's
  mouth (GOOBER's Sad flinching), chewed down into the rollers shaking and shrinking while its chips spray out in its
  rarity's colours (`StallController/Shred`), then the machine kicks and its Gold pours out of the chute coin by coin
  (`CoinsController.Pour`). The seller's Gold is told before it is added and held back (`CoinsController.Hold`) until
  those coins land.
- **The dice and PolicyService**: a roll is a paid random item only once Gold bought with Robux pays for it, so a
  player who bought a Gold pack this run (`MatchService`'s grant calls `StallService.GoldBought`, kept by UserId for the
  match) has no dice where paid random items are restricted for them; the server refuses their roll, and a stall
  already standing takes the die off their counter (`Stall.DiceGone`). Everybody else keeps them.
- **The Mythic Chest** (`EProducts.MythicChest`, 99 Robux; where paid random items are allowed;
  `ChestShow`, Animations.md 66): its own rig and 11 clips. Once the stall is stocked the hole bursts open (the map's
  `StallHole` lid hidden on the client, walls round it that shut nobody in (`Client/Utils/holeWalls`), the `ChestHole` model's floor heaved up (`Client/Utils/brokenRim`) and its lava
  rising; its rumble, spikes and fire are `Client/Utils/chestHoleFx`, VFX.md 108) and it comes up out of it (Rise: launch, its lid thrown open, a roar, a hard catch), hovers on its wingbeat
  and peeks at whoever is near. Its price stands over it in the world's lettering (a BillboardGui, 50 px, the Robux mark,
  within 70 studs), its odds in its prompt's tip; its prompt stands at the hole's middle and reaches 13 studs flat
  (`CHEST_REACH`, checked so on the server), so it is pressed from the floor round the crater. Bought (`Stall.AskChest`, the grant in
  `MatchService`, charged in any running match): a backflip (Take), a flight to its buyer (Fly), a flare before them
  (Brake), the rattle building to its pop (Open, chestFx's Legendary), three goods spat out of its mouth one at a time
  (Spit), then shut (Close), home again and down its pit (Dive), and another comes up after a while. **Both sides time
  it from `StallCore.Chest`** (`GO`, `FLY`, `BRAKE`, `POP`, `SPIT_AT`, `SPIT_GAP`, `SPIT`, `StallCore.ChestGoodAt`): the
  server hands each good over as its client shows it spat (the first about 5.7 s after the purchase): a relic of Epic or
  better, then each a one-use ability now and then or a relic of Rare or better. Change those numbers with the clips.
  Its relics ride it (`RelicsController.Ride`, `ChestShow.Ride`, relicShow's `TRide`): each flies out of its mouth to
  a place of its own round it (`ChestShow`'s `SLOTS`: the first high over the middle, the others wide to either side,
  in front of its lid), follows it as it follows its buyer, and is taken from there; the chest shuts only once every
  one is taken.
- **Pieces**: the models in `ReplicatedStorage.Models.Stall` (Stand twice) when there, stand-ins of their sizes
  otherwise; each built standing about the origin at its foot, and a copy is carried from there (never `PivotTo`: the
  hole's PrimaryPart came back with a turned PivotOffset and lay on its side); a stand rides one heart part, the rest
  welded to it; pad lights lit as goods land.
- **The way there**: a gold trail on the floor from the player's feet to the counter (`podGuide`, the pod's), until they
  first reach it, when it pours in.
- **Fossil Dig's hole** is 4 ground cells (16 studs) across, for the chest's wings (15.4 studs across as it comes up):
  the dress cuts `HOLE_CELLS` cells about ChestHole's pivot (an even count puts it between two cells, so the stall's
  pieces stand on z 3 there).
- Console: `rest` brings it; `shop chest`, `shop charge`.

**The Crystal Siege** (`EventsService/Kinds/Siege.luau`, PlanEvents.md section 6 item 21, built 2026-12-11, the
user's design, on its uploaded models since that evening (Models.md 88); banner DEFEND THE CRYSTAL; started in a
playtest from the server, not yet played through by a person):

- **When**: one of the kinds `startNext` draws, from its `FIRST_ROUND` (6), in the "Picked" group with the Hot Potato,
  the Boulder Run and the Crusher. Console: `event siege`
  (`EventsService.Start`).
- **Never in the Spider Cave** (`NeedsSky`, the user's, 2026-12-24): its dome pokes through the roof, its rush rises past the walls, and its only 27 open
  spots are the floor held for the rest's pods and stall, so it was drawn and refused without a word. A set piece this big for a cave is designed for one.
- **Where**: an open space, never by a wall (the user's, 2026-12-11). The map is scanned once a match in the background
  (`scanMap`, from its first step: 300 nodes a frame) on a lattice of every third nav cell: open when rings at 8, 14, 20
  and 26 studs, sixteen points each, are floor on its own layer (within 1.6 of its height; six may miss, for a pillar
  or a crate), no wall stands within 25 studs (its barrels reach 23.2) and nothing at all in its plinth (9). A wall is
  `mapRoom.NearestWall`'s: a part rising 3 studs over the floor, within 12, and 6 long one way from above, so thin
  pillars, lone crates and hurdles never count (round 4: a box test took the Baseplate's props for walls and found
  no spot in its open middle). As it is let go, one of the 6 open spots nearest a standing player that some player's
  field reaches, 10 studs from every player and under no dome, turned (12 ways) so no turret or gunner's seat stands on
  a prop. Until the scan is done, or with no spot free, it waits 2 s before the next look. A map with none never gets it; a failed look waits
  2 s before the next (`startNext` asks every frame). The first turret faces the nearest player.
- **The layout** (`Shared/Core/SiegeCore`, both sides), about twice an avatar's size (the user's, 2026-12-11: "I want
  the player to feel tiny at the side of them"): one turret a player standing as it falls, at least 4 and at most 8
  (`LEAST_TURRETS`, `MOST_TURRETS`: solo, the player picks the side they defend and the other three fire on their own;
  the user, 2026-12-12, after a single turret riding round the crystal after the aim "feels horrible"; a turret past
  the players' is dealt to them in turn), turret `i` facing out at `yaw + (i - 1) * 2pi / n`, standing still and
  turning only its gun, pivoting 24 studs out (14 until 2026-12-12: no room for the gunner's view behind the body) and 4.8 up, its gunner's root 3.6 behind the pivot along the gun's way
  (on its handlebar, swung round with it as it turns; `SiegeCore.Seat`). Each owns a slice measured round the crystal
  (`HalfArc`: 360 / n + 45 degrees) where its rush rises and its own fire picks the crowd, but every gun turns all the
  way round its pivot (the user, 2026-12-12: held to its slice, the bodies that got behind a turret could never be shot;
  the slices' edges on the floor went with it): `Clamp` only holds an aim past its muzzles (`AIM_NEAR`, 10.2 studs off
  the pivot), on both sides alike. Its gun
  is `SiegeCore.GUN`, a TGun outside Data (never a player's), 0.085 s, pierce 1, no burst, a shove, dealing what
  kills the toughest body of the wave's draw in one shot (the rush takes more: below), worked out as it lands (the user, 2026-12-12: "the turrets should obliterate enemies"; at 40 times the wave's scale a solo
  player at wave 12 was overrun manning it). Once its dome is down each turret's foot is walled on the nav grid
  (`TURRET_WALL`, 4.5 studs round the pivot's floor, `navFoot`), so the crowd walks round a turret and its gunner, never
  through them (the user, 2026-12-12: a body inside the gun could not be aimed at); freed as it ends.
- **The crystal is a ward** (`DefenseService.HoldWard` / `PlaceWard`, a 12 x 12 plinth), so it takes no slot of the
  cap. Its landing (2.8 s after its zone) raises its dome, flings the monsters under it out past its wall
  (`EventsService/Shockwave`, the kinds' leaf: carried along an eased path over 0.6 s, `EnemyMovementService.Carry`: a
  push was spent on the crowd long before it crossed 56 studs, and the playtest left a few under it), lurches every other
  within 160 toward it (`EnemyMovementService.Push`) and sets its pull (`SetPull`, 0: every monster on the map goes
  for it and for no player, the user's, 2026-12-12: the worst a siege may do is lose the event).
- **Its dome** (the user's, 2026-12-11: the crowd from everywhere got there before the player could man a turret): the
  upgrade pod's (`GlobalShared/Utils/domes` under "CrystalSiege", its floor walled on every field with
  `Server/Utils/navFoot`; `domeFx` on the client), 56 studs round it (23 past its barrels' 33-stud reach: at 23 studs the guns
  poked out of it, round 3; it moved out with the turrets) for `SiegeCore`'s DOME_SECONDS (6) from the landing:
  no monster walks in, nobody inside is hurt, and nothing fires out: a gunner may fire under it (the user, 2026-12-12:
  "let the player shoot even before the dome has fallen"), each shot stopping on its inner wall (the server clips the
  shot, `domes.ClipTo`; every client draws it there and strikes the wall, `domeFx.StrikeDome`), and an empty turret
  waits for it to fall. The crowd
  the shockwave drew piles up on it, and it bursts as the rush begins; the siege's 30 s run from then (45 until 2026-12-17). A gunner's panel
  counts it down (SHIELD DROPS IN 5). Its health
  is 1,100 times the wave's damage scale, as much again for each player past the first; a bite of the wave's crowd
  lands 70% of itself (`CROWD_BITE`: its ward callback is handed the biter, a slam's or blast's too, through
  `DefenseService.Damage`'s `attacker`), one of the rush on a held side 16% (`RUSH_BITE`: a swarm of weak biters), one
  on a side nobody holds nothing. Broken, it ends (`SiegeEnded` 1) and every player gets
  the first step.
- **The waves wait for it** (the user, 2026-12-12: "a lot of waves went through because of that event"): from its
  landing to its end `RoundService.HoldWaves(EndsAt)` keeps any wave from being skipped (votes and auto-skip refused,
  the HUD's SKIP WAVE held as for a boss: `HudController` reads `EventsController.Siege.Bar`) and a countdown that
  starts or runs meanwhile runs to its end and then its own 5 s (`Rounds.Preparing` sent again with the longer time; the
  tick sounds only its last 5); let go early (broken, recalled), the countdown is cut back to 5 s. The wave in play
  still pours in and can be cleared.
- **Held sides** (the user, 2026-12-12: with every empty turret firing on its own the siege was won from anywhere):
  each player holds one side, the turret they man, else the one dealt to them as it fell (`SideOf`), worked out each
  frame (`markHeld`). A held side never fires on its own (left empty, it is silent) and raises the heavy rush; every
  other turret fires on its own, slower than a gunner (every 0.2 s against 0.085), at the crowd in its quarter first
  (it bites) and then its own rush (which bites nothing), so its swarm stands round it. Tuned with
  `tools/lune/siege.luau` (Balance.md section 9).
- **The rush is a swarm** (the user, 2026-12-12: "it should feel like a swarm, hitting the 200 count or more"): from
  the dome's burst and for 24 s, each slice raises packs of 3 within 4 studs of one spot (one `RoundService.MakeRoom`
  a pack) until it has its most standing, swelling as the siege goes: a held side a pack every 0.9 s down to 0.35 s, up
  to 40 rising to 110 standing (as many as its gunner lets stand: about 85 round a slow one, 56 round a quick one);
  every other side a pack every 0.45 s down to 0.3, 35 rising to 60, its turret firing every 0.35 s; the cap (255)
  holds the rest, so solo the map carries 200 or more. Each is the wave's draw (`RoundCore.GetPool`) **70 to 95 studs
  out** in the slice's middle 80% on its own layer (far from the turrets, the user's: "they should have a lot of space
  in between"; with no floor that far each try comes nearer, down to 60, just outside the dome), rising with no effect
  of its own, taking **2 to 3 of the turret's shots** as the siege goes on (its health set from the gun's blow, whatever
  the monster: "make them have more life to get more closer"), at 1 to 1.3 times the wave's damage and 1.05 to 1.35 its
  speed. Each is `Tags.Cursed` (pays nothing) and has
  `Components.HitShare` 0.15: every blow on it is scaled by that in `EnemiesService`'s `scaleOf` unless dealt inside
  `EnemiesService.FullShare(true)` / `(false)`, which only the turrets' shots are. Over, the rush crumbles from it
  outward over 0.7 s (the totem's way). **Its burst throws the crowd off its
  prizes** (the user, 2026-12-12: "so the player has some time to appreciate their rewards"): as clients draw it
  (`SHUDDER` after it is over, at once broken) every monster within 57 studs is tossed up and carried out past 63
  (`END_THROW`, `Shockwave`), then walks at 30% of its speed for 3 s.
- **Mounting** (`Siege.SiegeMount`, client): a turret's prompt (`SiegeTurret<n>`, F or a pad's L3, 0.25 s; drawn by
  `PromptController`) asks for it; the server mounts a free turret for a standing player within 9 studs of its seat (0
  gets off); `SiegeGunners` tells everybody who mans what. A gunner downed, gone or more than 7 studs off their distance
  from the pivot (1.2 s after mounting: their client moves them on only once told) is let go, and the turret fires on
  its own. **A gunner takes no blow** (a `CharacterService.AddGuard` guard that answers 0 for anyone manning a turret):
  getting on the big gun never costs a player their life.
- **Firing**: the gunner's client sends its crosshair and trigger about fifteen times a second (`Siege.SiegeAim`,
  unreliable); a manned turret fires on the server's clock while the trigger is held and an aim came within 0.4 s, one
  no player holds every 0.2 s at the nearest of the crowd in its own quarter within 70 studs (else its own rush, never
  a held side's or a boss), picked again the moment it falls, and only at a body its shot can reach (past `AIM_NEAR`
  and the muzzle: one at the crystal's foot held an empty turret's aim for good), so a side no player holds is never
  the one lost (the user's, 2026-12-12).
  Each shot is `WeaponService.ShootFrom` (the gun code's own `shoot`, its pellets, pierce, burst, shove and relics) from
  the muzzle 9.2 studs along the barrel, in the name of its credited player (its gunner, its last, or the one it was dealt
  to). Its gun hits one body a shot (pierce 1, no burst: with pierce 3 and a burst one shot cleared a line of the rush,
  and once every gun turned all the way round a held side could not be lost). `SiegeShots` (unreliable) and `SiegeAims`
  (10 a second) draw the others.
- **No kill pays while it stands** (the user, 2026-12-12: coins flying in all through it, the rush charging the
  ultimate): it takes every kill (`EnemiesService.AddKillTaker`: a taken kill pays as a cursed one, no `OnEnemyDied`,
  no `OnEnemyKilled`, so no kill Gold, no coins, no ultimate's charge, no kill counted), a turret's or a player's own.
  Each is a **soul** in the code, CRYSTALS on the screen (the user's, 2026-12-13: shards are the lab's currency):
  `SiegeSouls` flies it into the crystal on every client, counted to a turret's gunner or the player
  whose gun made it (an empty turret's fills the crystal but earns nobody a step: credited to the player it was dealt
  to, the first playtest reached EPIC without manning it), and the Gold a wave's body would have paid goes into its
  **pot**. `SiegeProgress` sends each their own souls and the party's.
- **The pay**, all at its end: over its time (`SiegeEnded` 0), recalled by `event clear` (2) or broken (1). Each player gets
  the pot's share of their souls among the players there (lost when none has any; paid when broken too: it is the
  wave's own Gold) and their step's pay: their souls' step (`SiegeCore.STEPS`: 0, 10, 22, 40, 64; GOLD, WOODEN, RARE,
  EPIC, LEGENDARY; broken, GOLD) paying 0.35, 0.7, 1, 1.4 and 2 times a player's part of the Gold Zombie's jackpot and
  of 60% of a Gem Zombie's in Gems. Each step past GOLD is a **chest** (`SiegeCore.CHESTS`: the Wooden, Rare, Epic and
  Legendary Chests, not when broken) that comes up out of the floor at their prize (`SiegeCore.PrizeAt`: beside their
  turret, 9.5 studs to its gunner's right and 1.5 nearer the crystal than its pivot, facing its seat; in front of it,
  the barrels stood over it), rattles and pops open `CHEST_OPENS[step]` after it (1.3, 1.6, 2.1 and 2.7 s: a rarer chest
  builds longer, each over its `chestFx` grade's Build), their Gold and Gems flying out of its
  mouth, and its relic (`RelicsCore.CHEST_ODDS`: Wooden 90% Common 10% Rare, Rare 85% Rare 15% Epic, Epic 85% Epic 15%
  Legendary, Legendary all Legendary) granted by the server as it opens, out of the same mouth (`Shared/Utils/
  chestShapes`). Both sides time the prizes alike (`SiegeCore`'s SHUDDER, PRIZE_FROM, PRIZE_EVERY, `PrizeOrder`: lowest
  step first, the list's order within a step). The chests are drawn by `huntPieces.NewChest(..., name)`, the hunt's,
  each opening by its rarity's grade (`Client/Utils/chestFx`, VFX.md 97). The
  console's `siege <crystals>` ends one standing as held with that many (`EventsService.WinSiege`).
- **The client** (`EventsController.Siege` feeds `Client/Utils/siegeShow`; pieces `siegePieces`, copies of
  `ReplicatedStorage.Models.Events.CrystalSiege` on a heart each, every bone a Motor6D, every light a mesh; effects `siegeFx`; the fall, crater and blaze are the pod's and the meteor's; filmed by
  `Assets/effects/siege/preview.sh`): see VFX.md, "the Crystal Siege". Mounted, this player's body is held at its
  seat (put back before the physics step and before it is drawn), `WeaponController.SetMounted` (by name: a pod's seat, a dragon and an emote put it by too) keeps its own gun from
  firing or turning the body, the view is held in third person behind the body whatever the player's zoom
  (`CameraController.Seat`: 4 studs over the root of the seat the look puts the body at, right and up of it, 11 studs
  back, never within 8.5 of the crystal's line; Halo's stationary turrets; at 2.5 up the crosshair sat on the gun;
  first person comes back on getting off), its held gun is hidden (`LocalTransparencyModifier` over
  `wornLooks.ToolDescendants`, for every gunner on every client) and `BodyPoseController.GripOf` puts both hands on the
  turret's grips; the trigger is `WeaponController.IsTriggerHeld`, the aim `AimOnBody` or the crosshair's ray on the
  arena (the phone's fire lock pulls both: `WeaponController.AutoTarget`, while it has a body in sight), and its shots are drawn at once on this client (`siegeShow.Own`, through `WeaponController.ShowShot`), the
  server's own ignored for its turret. Its gun (and the body on its handlebar) turns after the aim round its pivot,
  eased fast (`OWN_AIM_RATE` 22, `turnAim`): the crosshair's point jumps as it passes on and off a body nearer than the
  floor behind it, and drawn as it came the gun snapped round. Over, every gun droops straight out as its power goes. A jump gets off. Its panel (`HudController/SiegePanel`, in `EventPanels`): the
  time draining, the crystal's health in a `HealthBar` (teal souring to amber), GET ON A TURRET! while this player mans none, CRYSTALS rolled up
  and the PRIZE step punched in its colour; closing banners `SiegeDone`, `SiegeBroken`, `SiegeGone`. Its cues are
  borrowed (`siegeShow`'s `Cue`) until a sound round.

#### DeepService (the map after wave 20; 2026-12-28, headless only: not yet played)

What a squad gets for staying (PlanDeep.md is the plan, `DeepCore` its numbers): after the bosses of waves 20, 40, 60, 80 and 100
the map comes to its next stage. Lava breaks out of a great pool, ground sinks, rises and topples, the waves get tougher and pay
more Gems, and from wave 40 the bosses are giants standing in that pool. Only the Spider Cave and the Fossil Dig have it (a map has it
when it has field files).

- **The gate** is `DeepCore.IsOn(mapName)`: `MapsCore.DEEP.IsLive` (false: on in Studio and the test places alone, `MapsCore.HasDeep`) and the `Deep` switch. RoundService
  asks it as a run begins and keeps the answer (`deep.IsOn`). Off, every number of a run is as before (run, sim and economy.luau give
  the same output). A headless tool reads as Studio: `DeepCore.Forced` answers for it.
- **The ground is data**: `Shared/Fields/<Map>_<stage>.luau`, written by `Assets/effects/core/field/to_luau.py --all` (never by hand),
  each file the WHOLE of its stage, what stood before it marked `old`. `Shared/Utils/coreField` reads it the same on both sides: where
  the lava is, when its front gets there, where the ground stands at a time. A later stage's times start at `coreField.LATER`. What the
  rows mean to the server: `Assets/effects/core/field/SERVER.md`.
- **A stay**: `RestService.goOn` hands the run to `DeepService.Stay`, which begins the stage and calls back once the grid is baked on it (7.8 s);
  RoundService stays `Resting` meanwhile, so no pod, event or body comes. `Ground` takes rows away by making them unsolid
  (never moved or destroyed: the clients find the map's parts by where they stand; Ledges and Posts leave the tree, the bake reads
  those solid or not) and lays unseen boxes in `Arena.Deep`. All of it is given back by `Reset`, with the grid.
- **Bodies on ground that moves are their own client's**: `DeepController/Body` lifts this player's with the ground (`GroundAt`) and flies the
  throw the server asks for (`EDeepActs.Throw`: whoever stands where lava or something heavy is about to come, with no dry
  floor a step away). The server stands whoever did not move where they were to be. The body is lifted until the last plate lies still
  (`coreField.StillAt`). A later stage's lava breaks out within a second, so its first look comes at 0.3 s (`DeepCore.Coming.THROWS`).
- **The burn** (`Lava`): players only, 10% of full health a half second, from the same boxes that are drawn and from the front's own time;
  a jump over it and dark crust do not burn. The crowd walks on lava, so floods and torn strips change no grid.
  A giant's own lava burns on the same clock (`DeepService.Burn`), handed to `coreGiant` by `BindField` with `Flood`, `Tear` and `DryFor`.
- **Whoever sets something down on the map is told**: `mapRoom` refuses spots by lava (`SetLava`), `arenaMap.GiveUp` drops places, map chests
  sink and stand again elsewhere, weapon pads move, `MapCrystalsService.Drain` keeps drunk crystals from growing back. What keeps nodes over a bake: `navFoot`
  walls itself again on `ArenaCore.OnBaked`; anything new that keeps a node has to do the same.
  A mission's drill or crystals still standing leave first (`MissionsService.LeaveGround`, `TMissionKind.Leave`): paying nobody and counted as nothing, they come again.
- **The later grounds' own rows** (`Ground`): `Plates` (the floor in blocks that come up, solid once they are at their rest; whoever is still inside one is stood on it), `Clear`
  (floor that slides away: whoever is on it is thrown clear), `Lifted`, `Cut`, and `Shade` (stones up with a level of the flood, gone with `EndFlood`). The Core's flood is
  `DeepCore.FLOODS` levels and one past them, which is all floor whatever the rows say. The strips a giant tears out are one list for the run (`DeepCore.Tears`).
- **The tide of a giant's fight** (`DeepService/Tide`, `DeepController/Tide`; `Shared/Utils/coreTide` answers both sides and coreLava the same: platforms, front, curves). It follows the giant himself, whoever
  brought or took him. **Told** (5 s: `RoundService.BossDue` says one is due, the tide holds him by `HoldBossArrival`): the platforms of the ground's `Course` come up, solid from 2.5 s, whoever
  is still far is thrown to one. **Rise** (his entrance, on real time, which the match's clocks are not on): the front leaves the pool as his hands come down (`RISES_AT`), over at once with a skip.
  Everybody is stood on a platform as he comes and again as the match is let go; the downed are moved there too (`CharacterService.FellAt`), what is left of
  them thrown with them on every client (`EDeepActs.Pile`, `reviveFx.Throw`), and later whoever joins or is stood up. Places 3.5 studs in from a platform's edge go first. **Up**: every
  floor of the grid burns but a platform. A `sinks` platform stood on for 5 s shakes 1.5 s and is under for 6, never beside another that is, and none while a giant asks (`Hold`).
  **Fall** (from his last hit, nobody burns): the front runs back out from his fall's blow in 6 s, each platform goes 2.5 s after it has passed, and whoever is on one over lava that stays is thrown to dry floor first.
  RestService opens the rest after it (`FallSeconds`). The Core's `level` platforms go with his flood; his others stand until his ending is over.
- **The crowd is kept as small as the platforms bear** (`DeepCore.TideAlive`: how many by giant and players, and the seconds between two that come, `RoundService.CapPour`): his whole wave has poured in by the time he comes, so what is up over it is owed
  again while he is told of (`thinCrowd`: the far and unseen at once, the rest by the crowd's burrow, nobody under half health; `DeepCore.TIDE_TAKES_BACK`). Another comes for each that dies; nothing from his last hit
  until his lava has run back, and that time is no slowness of the squad's. The Core's owed are let go of with his ending (`SetEnding`). Checked by `deepwaves.luau` (PLAYERS=1 to 4).
- **The tide bakes nothing**: a platform's top is within a step of the floor under it, so its nodes are lifted (`coreTide.Restand`: only those of the platforms that changed) and given back to the last number; every node
  id a chest, a pad, the stall or a crystal keeps stays good. Whatever stands for many waves keeps off `Course` rows (`mapRoom.CanStay`).
- **The great plates of stages 3 and 4 are let through while his lava lies over them** (`Ground.MovePlates`): a body there is on the floor under the plate, in the lava as it is drawn, and burnt. They
  stand again 0.7 s after the front has run back past each, as they are drawn, and whoever is in one is stood on it. The crowd's grid keeps their tops.
- **Whoever stands dry off the platforms while he is up** (a wall top, a rock, a counter) gets a warned burst (`DeepCore.Burst`) under them after `OUT_SECONDS`, and again; one that lands throws them to the nearest platform.
  In the last of The Core's flood the next is told of as soon as one has landed: nowhere is safe.
  `DeepService.OutFor` is that time (0 on a platform, in the lava or hopping through it), and the giants aim at them first. All three checked by `deepfloor.luau`.
- **The last of the flood**: `coreTide.FloodClimb` is how far his lava rises over where it lay (by map, `FLOOD_CLIMBS`: the cave's covers the rock pillar by his ring), what burns on the server and what coreLava draws alike.
  As it runs back (`Ebb`), the platforms only it took stand again on both sides, those of a lower level stay under. A client's `Tide.Reset` with every stage leaves nothing of the one before.
- **One bake at a time**: a stage begun or given back drops the bake still going (`dropBake`), and `ArenaCore.Bake` puts out its grid and posts together at its end, so the last ground's grid is always the one that is out.
  A restart's is spread over frames too (the squad is there); the old grid answers until then.
- **The stones between two tides** (`Course` rows marked `after` or `waves`) stand over lava that stays: `waves` from when their ground is baked, both again as a tide has fallen back.
- **One event for all of it** (`Deep.Told`, the game network's last id): what comes later is an act in `EDeepActs`, never an event.
- **The waves**: the boss's wave and a slow squad's smaller waves are every run's (`WayCore`, with seconds of its own past wave 20 here); each stay raises the bodies' health and damage (never a boss's), how the crowd hunts and how the
  fight is paced (`director.Raised`), and pays its Gems `DeepCore.GEMS` times over (never a giant's own, `RoundCore`'s `GIANT_GEMS`). Past wave 100 there is no boss, every wave is tougher than the last, and pods come every 20
  waves with a quiet of 45 s. Balance.md section 9, "After wave 20".
- **The first five waves after a stay hit hardest** (`DeepCore.Surge`: more bodies, tougher, fading), and the HUD counts to the next way out (`escapeWords`: WAVE 27/40, ESCAPE).
- **Stage 5 has no ground of its own** (after The Core): `DeepCore.Raw` hands the fourth's, `Field` reads it as lying there for long, and `begin` treats the
  stage as one asked for at once: nothing moves, throws or stops burning.
- **What is drawn** is `Client/Utils/coreLava`. Its working copy is `Assets/effects/core/lava/next` (its films run on it): take what `src` has over first (`from_src.py`, by hand where both changed), then
  `put.sh` writes only the files that differ, what is required first. Pictures' ids by `images.py` from `lava/ids.json`.
  A stage is built and the one before it cleared a share of a frame at a time (`Pace`, `coreField.Read`'s `wait`, coreLava's `goOn` and `sweep`): a module's `Clear` throws its parts away through `Bin.Throw`, never
  `Destroy`, and a new loop of a build calls `Pace.Wait`. Done in one frame it held a phone for 145 to 174 ms.
- **How the tide is drawn** (`coreLava/Engine/Tide` and `Platforms`, by `coreTide`'s curves alone, so any second of it stands by itself). `Lakes/<Map>_<stage>` (written by `lava/tide/lakes.py` from the grid's dump of that
  ground) has the great lava as it lies (some 40 to 130 slabs, 22.3 on the dig and 3.6 in the cave round him, every other height of floor its own), the 400 pieces its front breaks it in, and the flights of steps
  it runs down as one slope (a slab a step was a bar of red a step). **Told, nothing that does not burn looks hot**: the floor keeps its own colour, with amber light in its joints and bricks that tremble. The pieces run, the slabs lie
  in their place in the same frame and colours; what the stage has under them is out of the world meanwhile. A new ground, or another `Sheet`, needs `lakes.py` again. Films: `lava/tide/film.sh`.
- **The Core's flood over his tide**: what is drawn asks `DeepCore.FLOODS` which level is the last and never the field's rows (they may have some of it): past it every platform goes and the lava climbs
  (`coreTide.FloodClimb`, by map: the server burns as high; the cave's is high enough to cover its rock pillar). `Engine.Flood` only writes the level down; `stepLevels` hands it on in the frame, with the tide's own word in, for who comes in late is told of the floods first. As it runs back, what only the last one
  took stands again and what a level of its own took stays under, as the server's do. Check: `tools/lune/deepdrawn.luau`, which plays the server's `Tide`, the client's and the drawing together.
- **From stage 3 on a rest's boss chests stand where the floor is dry**, up to 60 studs from the shop and not in their row: lava takes a quarter of the floor.
- Console: `deep <stage>`, `wave`, `boss due` (Commands.md). Check: `tools/lune/deepfloor.luau`, and `STAGE=<n>` before `bosschests.luau` for the chests on a stage's ground.

#### UpgradesService (the run upgrades and the upgrade pod)

PlanEvents.md section 3, built 2026-12-11. **The game never stops for an upgrade**: no pause, no held countdown, no
untouchable picker (the old `Tags.Picking`, `TimeService.SetHeld` and `RoundService.HoldNextPrepare` are gone).

- **Owed and called**: every `UpgradesCore.WAVES_PER_POD` (5) waves' kills owe each player `HANDS_PER_POD` (2) hands
  of three cards (`RoundService.OnRoundKilled`; the user, 2026-12-11, before a hand every wave and a pod every 3), or
  `POD_EVERY_SECONDS` (120) of countdowns and fights since the last were owed, with no pod out or owed, no boss and no
  rest, for a squad taking its time (2026-12-17: the count of waves starts again from either; a player with every
  upgrade at its top is owed none, `hasCardLeft`), and a
  pod is called with every hand owed, picked one after another at it (the HUD marker says x2). A card adds
  `UpgradesCore.PICK_SCALE` (2.5) times its upgrade's `Value` and each upgrade goes to level 2, so the run's cards add
  up to what a hand a wave did (Balance.md section 9). Never while a boss is coming or up: one out takes off with its
  hands still owed (a dealt hand stays as it was), and a pod brings them `AFTER_BOSS_SECONDS` after the fall, **and only once its rest is over** (the user, 2026-12-13:
  `RoundService.IsRestTime`, from the fall until `EndRest`, the extraction included), so it never lands among the
  players picking whether to go. **Never
  with an event** (the user, 2026-12-11: one thing at a time, so a pick is never cut into): a pod due waits for the
  event running (`HoldForEvent`), and one out or due keeps every event from starting (EventsService retries it once
  the pod has gone). **And a quiet between them** (the user, 2026-12-12: always having one thing to do was
  overwhelming): after an event (its end's show included, `Settles`) or the pod ends, neither comes for `EventsService`'s `QUIET_SECONDS` (12), and an event
  starts no sooner than `EVENT_GAP_SECONDS` (45) after the last one ended, so skipped waves never bring them faster;
  EventsService holds the pod through its quiet (`HoldForEvent`). A boss is never held. The console's `upgrade` owes a
  hand and calls
  a pod at once (or adds it to the one open). A pod with no floor found (a party still on the helipad) is looked for
  again every 0.5 s.
- **Where** (`UpgradesService/Pod`): a random nav node 25 to 80 studs by path from the nearest standing player (200
  drawn; the user, 2026-12-12: across the map it was a race nobody could win) some player's field reaches, unwalled, level within 1 stud under its 5-stud foot and 8 studs clear of every player, with a floor some field
  reaches 10 studs out in front of every face, and nothing of the map (`Server/Utils/mapRoom`) in its body (9 x 13.5 x
  9) or in a lane 6 wide and 5 tall through each pair of facing faces out to 13 studs (the user, 2026-12-11: it landed
  in a maze wall, hiding a card and the die; the nav grid alone misses a wall thinner than its 2-stud cell, 8% of its
  spots on the test map); with none found, rings 4 studs apart out to 48 round the average of the standing players'
  feet, and with none there a node anywhere. The middle card's face (the second) looks at the nearest player.
- **Its times** (`UpgradesCore`, on the game clock; `PodCalled` carries each player's own heat and the pod's whole
  time): called 2.6 s before it lands (its gold zone on the floor), the doors open 2.2 s after (hands dealt), hot for
  its first 3 s + 4 s a hand (the most any one player had on it as it was called, counted to 12: 11 s for the usual
  two; `UpgradesCore.HotSeconds`; every card shown and given one rarity higher, `RarityAt`; the server allows 0.3 s
  past it for a press in flight) **plus each player's own walk to it** as it was called (`Pod.WalkSeconds`: their
  field's path at 22 studs a second; the user, 2026-12-12: a far landing made the hot pick luck, not reaction), so
  whoever runs at once arrives with the same heat left wherever it fell; a player who came in later gets the bare heat.
  The rest is picked for whoever has not 25 s after the longest heat, off 1.6 s after the last hand is picked. Its landing throws the
  monsters within 11 studs (a Basic's health by nobody, then tossed and pushed) and walls its foot on the nav grid
  (`Server/Utils/navFoot`) while it stands; it hurts no player.
- **A pick** (`Upgrades.Pick`): the face's place in the hand, taken only standing within `POD_REACH` (14 flat, 10 up or
  down); `Picked` goes to everybody (who, the face, the rarity taken at, auto), so each client flies the card to its
  taker. `Upgrades.Reroll` at the die's face, same guards, priced as before.
- **Its dome** (`GlobalShared/Utils/domes`, `GlobalClient/Utils/domeFx`, VFX.md 89): raised at `POD_DOME_SECONDS`
  (1.35 s, when power turns on) at `POD_DOME_RADIUS` (28 studs, in the pod's telegraph gold, using the bosses'
  `Bosses.TRex` `ShieldUp` / `ShieldHit` / `ShieldBreak` cues) so a player at the open ramps and their third-person
  camera fit comfortably inside, shoving monsters out (`Pod.RaiseDome`) and walling its floor (`navFoot.Wall`). Inside it players take no damage (`CharacterService`), while waves still spawn around them (`NavService.Flood` expands out of a blocked source onto the open rim before clearing blocked nodes back to INF) and monsters still target them and punch the dome's wall (`EnemyMovementService` / `enemiesUpdate`, rippling it in `EnemiesController`). Outgoing shots and abilities collide with the inner wall
  on both sides (`sightCast` + `domes.Exit` / `domes.ClipTo` in `WeaponService`, `WeaponController`, `AbilityService`,
  `AbilityController`, `abilitiesArena`, `Spells/Eye`, `Frog`, `Skulls`, `Kinds/CorpseLance`, `OrbitalCannon`,
  `GraveGrasp`) and deal no damage or blast shove to bodies outside (`EnemiesService`, `WeaponService`), rippling the
  dome on hit (`domeFx.StrikePart` / `StrikeDome`). When the pod leaves, the dome bursts outward (`domeFx.Burst`,
  `Pod.BurstDome`), shoving nearby monsters back.
- **The client** (`UpgradePickController`: network, stats, the cards' SurfaceGuis and the marker;
  `Client/Utils/upgradePodShow` draws it all, `upgradePodPieces` clones `ReplicatedStorage.Models.Events.UpgradePod`
  (Models.md 81, with a plain Parts fallback), `upgradePodFx` its own effects over meteorFx's fall and landing,
  `upgradeCard` the designer's card on each face, `GlobalClient/Utils/domeFx` the scalable UV-scrolling dome).
  Each card out turns toward this player; while hot the pod burns out of its roof vents, its hull's seams glow
  through the Body's glow map, and each card shows HOT +1 and a fuse, doused one after another as it cools (VFX.md 88).
  Each player sees their own cards; a player with nothing on it sees its doors shut. Prompts are made on the client
  (`UpgradePod1`-`4`, house look through `PromptController.Draw`): F, a pad's L3 (X and the face buttons are abilities
  and the jump), held 0.25 s, 10 studs from the vase (`PROMPT_REACH`; the server allows `POD_REACH`, 18 from the pod's middle), line of sight on (the pod's parts take no ray). The reroll face's die is the
  Dice Cup's own (`Die1` of its model, squared by `diceFx.CUBES`, grown to 2.3 studs). Filmed offline by `Assets/effects/upgradepod/preview.sh`; VFX.md 88 and 89.

#### ChestsService (the chests on the map and the bosses')

PlanEvents.md section 12, built 2026-12-12 (the user's: SAMM's chests that turn up round the map, stand a while and
cost money, "and make the bosses spawn a chest for each player depending on their contribution just like the chests of
the crystal siege", each with SAMM's stream of light "to find them across the map"). Not an event: the one-at-a-time
rule of events and the pod leaves it alone. Numbers in `Shared/Core/ChestsCore` (both sides); network `Chests`
(`ChestPlaced`, `ChestOpened`, `ChestGone`, `OpenChest`).

- **On the map**: from wave 3 (12 game s into it), one every 30 to 50 game s while fewer than 2 + one every 2 players
  stand for sale, none in a boss's wave or with a boss coming or up; it stays 75 s (its last 10 warned) and sinks
  unbought. Its floor: of up to 10 floors some player's field reaches (level 3.5 studs round, an 8 x 5 x 8 box of the
  map clear, `mapRoom`), the one farthest from the chests standing, 40 studs from each and 24 from every player. A Rare
  Chest 15% of the time, else the Wooden: told apart by its model, light and sounds, **never named on a screen** (the
  user, 2026-12-12: the player learns it playing).
- **Its price** (`ChestsCore.Price`): 1.5 waves of one player's Gold at the wave it came on (a Gold Zombie's pot for one
  player over 0.7), times 1, 2.2, 4, 7 by grade, 12% more for each chest its buyer opened this run, rounded to 5 (120
  at wave 3, 375 at 10, 900 at 20 for a first Wooden). Each player's own: the client works it out from its wave and
  their count (`ChestOpened` carries the opener's).
- **A boss's**: as it falls (`OnEnemyDied`, `EnemiesService.BossDamage`, the bar's parts), each player's grade from
  their share of its damage against a fair share (1 / players: a fair share or more Legendary, 0.6 of one Epic, 0.3
  Rare, else the Wooden; solo always the Legendary), the health they gave back to teammates under it added on top
  (`EnemiesService.BossHealing`, 0.1 a whole bar, 0.5 at most; its Gold goes by the damage alone). **It comes down by the trader's
  stall as the rest opens** (the user's, 2026-12-26: where the boss fell it was missed; `RestService.open` calls `OpenRest`): 3.6 game s in,
  once the pods are down, at the nearest good floor to the stall's opening (`shopSpot`: 21 studs off it) facing its player; **a squad's stand as one
  arc round the opening** (`layArc`, 2026-12-27: each at the nearest floor of its own, they lay scattered round the pods), the same walk each (27 studs for two, 35 to
  43 for three, 42 to 44 for four), 9.5 apart, facing the shop, landing 0.35 s after one another along it; with no room for an arc each has the nearest floor
  again. **Never on anybody** (2026-12-27): the places are picked as they come down, 16 studs off everybody standing (8 where there is none so), and one of
  a row somebody has walked onto since waits 1.5 s for them, then comes down beside them. Everybody sees every chest, with its owner's name over it within 34 studs (YOURS on their own); the prompt, the **arrows
  and screen mark until it is opened** (`ChestsController`'s `ask`; the stall's own arrows wait for it) are the owner's alone, and go round
  the others'. It stands the whole rest, and one still shut as the rest ends opens itself for them wherever they
  are, before the pods' pay (`PayOwed`), and so does one still owed, landing or shut as the squad falls, before the results
  (`MatchService.endMatch`; a squad revived there has it already). A boss with no rest to come (the console's) leaves them 2.4 s after its fall on a ring 15 studs round where it
  fell, for 45 s. `tools/lune/bosschests.luau`. It throws 0.7,
  1, 1.4, 2 times a player's part of the Gold Zombie's pot and of 60% of a Gem Zombie's in Gems.
- **Opening** (`OpenChest`): a standing player within 11 studs (flat, 2 of slack) and level; for sale, paid now
  (`TrySpendGold`, refused on the client first with NOT ENOUGH GOLD). It pops `ChestsCore.OpensIn` later (0.6 s of its
  Gold flying in, then the siege's 1.3 / 1.6 / 2.1 / 2.7 by grade): its relic granted out of its mouth
  (`RelicsCore.CHEST_ODDS[grade]`, `RelicsService.GrantRolled`). The crowd within 15 studs is thrown out and dazed
  the moment it is opened, not as it pops (`EventsService/Shockwave`, the hunt's throw).
- **Its ward** (`ChestsService.Ward`, every chest's opening: this one's, a hunt's dug chest, the Crystal Siege's
  prizes; VFX.md 109): an OPEN dome (`domes.Set(..., isOpen)`) `ChestsCore.WARD_RADIUS` round, its floor walled on
  every field, standing until the last find has landed (`ChestsCore.WardSeconds`, from `RelicsCore.FOUND_HANG`, which
  relicShow's hang reads). No monster walks in and nothing hurts a player inside (`domes.Shelter`: CharacterService,
  and the crowd only punches its edge, enemiesUpdate), while shots, abilities and blows cross it (`domes.Around`,
  `Exit`, `Clip` and `NearOutside` see sealed domes only). It falls with a soft shove (`WARD_FALL`). Clients draw it on
  `ChestWarded` (`Client/Utils/chestWard`): the circle and a low wall of light up off its rim (four curved Beams), lit
  where a melee punch lands (EnemiesController's `Tomb.Ward`).
- **The client** (`ChestsController`): the chest is `huntPieces.NewChest` (its moves by grade, chestFx), its light
  `Client/Utils/chestBeam` (VFX.md 98). One for sale strikes down out of the sky and the chest comes up through the
  floor, nudges every 3 to 6 s (`huntPieces.Nudge`), flickers its last 10 s and sinks with its light pulled up
  (`huntPieces.SinkAway`); bought, coins fly out of its buyer into its mouth, its light surges, it rattles (its grade's
  `BuildCue` timed to land on the pop) and pops as its light falls into it. **Its tag** is plain words in the display
  face with a dark outline, no plate (SAMM's): the coin and its price (gold, grey while this player is short, flushed
  red on a refused press) or YOURS / its player's name, and its seconds when warned. It stands over the chest on the
  screen at any camera tilt: hung on the chest's middle, `StudsOffset` (the camera's up) its round reach, `SizeOffset`
  0.5 so its foot is there; it fades in within 34 studs of this player (its prompt reaches 11). Prompt `ChestOpen` (F,
  a pad's L3, held 0.25 s), OPEN and its price. The console's `chest [grade] [here]` puts one for sale now.
- Not playtested by a person: a map chest came up on its own in a Studio playtest (2026-12-12, wave 3) with its light
  and tag drawn and no error; buying and a boss's chests are unplayed.

#### RelicsService (the run's relics)

**The Crusher** (`EventsService/Kinds/Crusher.luau`, PlanEvents.md section 6 item 22, built 2026-12-11 of Parts from
the user's "a big thing coming from space just to crush the enemies and collect things"). Its numbers both sides read
are `Shared/Utils/crusherTune` (sizes, beats, the pay curve and its words):

- **When**: one of the kinds `startNext` draws, from its `FIRST_ROUND` (5), group `Picked` (never right after another of
  the four picked that day). Console: `event crusher`.
- **Its size**: drawn 11 / 8 times its file (`crusherTune.SCALE`, 2026-12-12, for the fantasy), every size in
  `crusherTune.Size` the file's times it, `CrusherButton`'s aim piece too (written out: Data cannot read a Game
  module); its file is painted at 11 a stud for the game's 8 as drawn (Models.md 90). A plate 27.5 studs across, the
  whole press 52 tall.
- **Where**: 25 to 52 studs from a random standing player, its whole 27.5 x 27.5 plate (sampled every 2.5 studs) on
  floor some player's field reaches and level within 1.6, every player 4 studs outside its square, nothing of the map
  in it 52 studs up (`mapRoom`). Square to the world, so its square is a flat test. The crowd walks under its plate:
  it blocks no nav node.
- **Its loop** (`Events.CrusherFalling`, `CrusherCycle`, `CrusherTrigger`, `CrusherImpact`): it lands 2.8 s after its
  warning, plate first (a crush that pays nothing); then each cycle holds 0.55 s, rises 1.5 s, charges 5 s and is armed,
  slamming 0.3 s after its button is struck or on its own 6 s later; four slams, then it lifts off (`CrusherEnded`).
  The bodies under its plate are counted for the clients at most five times a second while it hovers (`CrusherCount`).
- **Its button is a prop body** (`Data/Enemies/CrusherButton`: `IsProp`, `Tags.Cursed`, `Tags.Rooted`, one slot out of
  the cap through `RoundService.MakeRoom`, shown to everyone). Its feet are at the plate's middle and tiny (the crowd
  walks through them), but its one aim piece (`AimPieces`) is up on the press's mast, so every gun and ability hits it
  there and a shot at the crowd under the plate never meets it. Immune (`Components.Immunity` at `math.huge`) until
  armed; the first blow on it while armed (`EnemiesService.OnEventHit`) slams the press and gives its health back. An
  area blow that reaches it while armed slams it too. With no room for it, the press only slams on its own.
- **Armed, its button is an aim magnet** (`TEnemy.IsAimMagnet`): the client's Crusher kind lists it in
  `WeaponController.Magnets` with `crusherShow.Blocks` (inside the hull or plate, from crusherTune's sizes: its parts
  cannot be raycast), so a crosshair on it or near its edge (`MAGNET_PULL`) aims at its middle ahead of every monster,
  and the server's `shootMagnet` puts any bullet aimed into its piece (`GunsCore.InPiece`, `MAGNET_SLACK`) into it
  whatever is in the way (flying and lobbed ones when they get there, no blast). The shot is drawn curving round the
  press (`magnetCurve`, gunFx's `arrive`). Spells and abilities still fly straight at it.
- **A crush**: every wave body under its plate (its square 0.5 wider, from 3 under its floor to 12 over it; never a
  boss, a prop or a treasure) is killed as an overkill by the shooter's character (`KillMultiple`: their kill Gold and
  ultimate meter; nobody's on its own or on landing). A standing player under it loses half their max health, never
  the last point, and is pancaked on every client (`BodyPoseController.Flatten`: laid flat on their front, limbs
  splayed, 1.1 s; the body itself never changes).
- **Its pay**, every slam to every player alike (`CrusherImpact`, credited): a quarter of the Gold Zombie's jackpot for
  the wave and party and of 60% of a Gem Zombie's in Gems, times `crusherTune.Share(count)`: (count / FULL) ^ 1.6, at
  most 1.6. `FULL` grows with the plate's area (30 x `SCALE`^2, 57), so a crowd as thick pays as it did under the
  20-stud plate: ten under it pay about a twentieth of a full slam, 28 a third, 57 all of it.
- **Drawn** by `Client/Utils/crusherShow` (`crusherPieces` the uploaded press at `ReplicatedStorage.Models.Events.Crusher`,
  Models.md 86; `crusherFx` its effects; VFX.md 93), its
  panel `HudController/CrusherPanel` (charge bar, SHOOT IT!, a pip a slam, the count under it, Gold and Gems), its
  closing banners `CrusherDone`, `CrusherNone`, `CrusherGone`. HudController reaches every event panel through
  `HudController/EventPanels` (its main chunk is at the 200-local limit): a new panel goes there, never in a local, its
  state under the same name (`BossBar` tucks the NEXT BOSS strip away while any of them is up: UI.md, Every event panel).
- Its cues under `Sounds.Events` (shipped 2026-12-12, `Assets/sounds/Review/Crusher/`): `CrusherStart` (flat),
  `CrusherFall`, `CrusherBrake`, `CrusherLand`, `CrusherHum` (Looped, fading over the lift-off), `CrusherRise`,
  `CrusherTick` (12% higher a cell, the last on the frame it arms), `CrusherArmed`, `CrusherBeep`, `CrusherButtonHit`
  (its data's, on Crowd), `CrusherButtonPress`, `CrusherAuto`, `CrusherCock`, `CrusherSlam`, `CrusherMiss`,
  `CrusherPay` (8% higher a tier), `CrusherRetract`, `CrusherLift`. A crush and a pancaked player have no cue of their
  own: the kills' overkill and mass-kill sounds voice the crush, the player's own hurt the pancake.
- Playtested 2026-12-11 (one run, wave 5, one player, a server probe starting it and filling its plate): the landing
  crushed the 14 put under it; four slams, two shot by the player's own gun and two on their own, caught 25, 31, 17
  and 31 and paid 13, 18, 7 and 18 Gold (56 and 3 Gems in all); it ended on time. The crowd flows under its plate in
  waves as it chases (0 to 75 under it within two seconds and back), so picking the moment is real. A second run put
  the player under a slam the probe shot: 88 health to 28 (half of 120), named among the pancaked, 26 crushed; laid
  flat as drawn. Its count over it hid behind the HUD's top panels up close, so it stands in the gap between hull and
  plate (`crusherShow`'s `LABEL_AT`); not yet seen there, as Studio's `screen_capture` draws no BillboardGui.

**RelicsService** + **RelicsCore** (PlanRelics.md): the run's items, found in a run (for now one out of each treasure
hunt chest, `EventsService/Kinds/Hunt`'s `relicTaker`: Common, a 10% Rare), kept for the run, every copy stacking
(`RelicsCore.Amount`: a value, so much more a copy, a cap), an Ammo relic held one at a time. Data in `Data/Relics`
(`TData.TRelic`, ids `ERelicsIds`): `Stats` (passives) and/or a `Kind` with its `Numbers`.

- **Stats** go into the one passive sum: `Utils/relicsHeld` (the server's leaf, the cards' `upgradeStats` twin) is read
  by `Utils/passives` (`Get` and `Shape`) and by CharacterService's armour (one cap with the cards'). The client sums
  the same copies (`RelicsController` hands them to `wornEquipment.SetRelics`), so walk speed, fire rate, haste and a
  weapon's shape (crit chance) are worked out alike. A Frog Heart's max health is followed on the standing body
  (`CharacterService.AddMaxHealth`); `RelicsService.ResetRun` runs before CharacterService's.
- **Kinds** (`RelicsService/Kinds/*`, contract `Types.luau`): `Hit`, `Killed`, `Guard`, `Cast`, `WaveCleared`, `Laid`,
  `Afflicted`, `Exploded`, `Step`, `Changed`, `Clear`, called only for players holding a relic of that kind (`hooks`,
  rebuilt on every change). `Kinds/Shared` deals their blows (a burst, by share of health, an arc's leap drawn as a
  shock's) in the holder's name and tells clients (`Relics.Proc`, throttled). The hooks: `WeaponService/Hit` and the
  abilities' field call `RelicsService.Hit` (so a tick, a debuff's burst, a trick or a relic's own blow never sets a
  relic off); `EnemiesService.OnEnemyDied`; `CharacterService.AddGuard` (each kind's `GuardOrder`: Shell, Thorns, then Candle);
  `RoundService.OnRoundCleared`; `AbilityService.OnCast` (a Cast that answers seconds starts a Red Moon's boost:
  every other relic one copy more, `relicsHeld.SetBoost`, told with the booster's id); `DebuffsService.OnLaid` and
  `OnAfflictedDied`. What only some kinds need is the contract's (`GuardOrder`) or the record's (`Recharges`: the HUD
  shades a card for its deed's seconds), never a kind's name in `init.luau` or the HUD.
- **Passives only relics feed so far**: `DefenseHealth` (statues and pods, where each is put down), `FreshDamage`
  (EnemiesService's `scaleOf`, a body at full health), `PoisonRamp` (DebuffsService's poison tick by how long it stood).
- **A deed's damage waits a step** where it answers a kill or a blow (Bomb, Fleas, Thorns, Candle's throw, Keg): never
  inside the blow or kill that set it off.
- **A find in the world** (`Client/Utils/relicShow`, played by `RelicsController` for every player's find from a place,
  VFX.md 95): the relic's own model thrown up out of where it was found, hanging in a shaft of its rarity's colour with
  streams, rays and orbiting pixels, then pulled into its taker (upgradeFx's rings on the body). `RelicsController.OnFound`
  fires as it lands, so the HUD's card and toast come only then; a sync or a find from nowhere fires at once.
- **The HUD** (`HudController/Relics`, 2026-12-12, the user: as Survive a Million Monkeys' contraband): **relics are
  drawn only on the squad screen**, never on the fight's HUD. Each player's row holds a card a relic, 76 px (its model
  laid over the row's CanvasGroup, as a ViewportFrame draws nothing inside one), eight a line; a row is two lines tall
  at most, and past sixteen the lines run on and the strip scrolls sideways under a bar in the row's colour
  (`Scrollbar.Build`'s `IsAcross`; the models' strip moved by the same scroll), as Survive a Million Monkeys'
  contraband does (2026-12-12, the user: the cards were "so tiny"). The strip's clip reaches a little past the cards
  each side, the models' strip is moved by the scroll in design px (CanvasPosition over the window's drawn width), a
  row that scrolls is taller by its bar's room, and a card has no glow at rest (the clip cut a row's glow off in one
  straight line); a card lands, punches, bumps on each deed, shades through a recharge and
  reddens through a boost, on `state.Relics.Clock` (run while the screen is drawn: `relicCards.Wake` as it opens). The
  column's words say how many the local player holds and how to drop one (HOVER, TAP or SELECT by
  `Pad.IsTouch` and `Pad.IsActive`). A card under the hand (or the pad's selection) shows the tip (`Relics.Tip`: name,
  rarity, line at its copies, STACK, and DROP on one's own); a press or tap pins it until a press elsewhere; a card
  under the tip itself never takes it (its hover is deferred a frame). The toast (`HudController/Toast`) is the fight
  HUD's one announcement card, for a find, a drop and a weapon upgrade bought, told in turn (`toasts` in init: a run of
  finds waits its turn, each staying less long while more wait, never cut short by another find; a weapon upgrade goes
  first, cuts a relic's short in `Toast.CUT` and is not followed by it again, and a buy over a buy keeps the card up
  with the new gun), fading whole (its group has room for the card's glow, its well fades inside it). Benches: `tools/uimatt/Hud.story.luau` (Squad, SquadTip, SquadTipMate, SquadDrop) and `Relics.story.luau`
  (the toasts, Weapon and Cut included, and tips). Console: `relic give|take|clear`.
- **Dropped and picked up** (`Relics.DropRelic` / `GrabRelic`, client to server): DROP throws one copy of one's own
  (never a boost's) on the floor 3 studs in front, or round the body clear of the others, never down a ledge; it lies
  there for anyone in the run until the run ends (`Relics.Dropped` / `Taken`, synced to a late joiner). The server
  takes a grab from within `RelicsCore.GRAB_REACH` + 4 of a standing player; a grab is no find (the Index counted it
  once). Drawn by `Client/Utils/relicDrops` (thrown on an arc, its model hanging over a short shaft of its rarity's
  light, a GRAB prompt on F / L3 in the house look) with the tip over it (`Relics.NearTip`: DROPPED BY). As in Survive a
  Million Monkeys the relic stands between them: the tip just over its drawn top, the plate just under its foot
  (`PromptController.Draw`'s placement, `WorldPrompt.TPlacement`), both kept inside the screen, so a camera close and
  tilted down (first person) still shows them (2026-12-12, the user: over the relic they went off the top). A grab
  flies to its taker through `relicShow.Play(..., quick)`. A Turtle Shell keeps its recharge while dropped, so a drop
  and a grab back never readies it sooner. Played 2026-12-12 in the Game place by network requests (drop, the floor
  relic and its prompt, the tip, a grab and its toast); the buttons themselves were not pressed.

#### BossService (the Red Queen, `Server/Utils/redQueen`)

Built as the Crystal T-Rex below is: the same tools lent (one table, two `Bind`s), her state in `TBoss.Queen`, `Step` a frame before anything else moves
her (true while her show carries her: the rest of the frame is skipped). A boss has one of the two by its kit (`Armor`, `Swings`). Her fight is PlanBosses.md, "The Red Queen's own fight".
A goal-changer is any attack with `HealthLines` (`isGoalChanger`), so hers is an `Own`.

#### BossService (the Crystal T-Rex, `Server/Utils/crystalRex`)

What he has past any boss lives in `crystalRex`, which `BossService` lends its own functions to once (`Bind`, `TTools`) and calls every
frame (`Step`); it keeps its state in `TBoss.Rex`. The design is PlanMissions.md, "Mission 4's fight"; his numbers `Data/Enemies/CrystalTRex`.

- **Armor** (`TEnemyBoss.Armor`): how many pieces are off is counted by breaks, never read off his health, so a blow through two lines
  breaks both one after the other, the second as he gets up from the first. A break takes him off whatever he is in (`cancel`: run, turn,
  steps, warnings, rings; an execution's steps are kept, `TStep.IsScene`), waits while he is under the floor or in a scene over a body, and
  ends every Row standing. His moves by pieces off are `TEnemyAttack.Broken`. His look is his state (`EnemiesService.SetState`,
  `BossesCore.WithArmor`), so whoever is shown him late sees it.
- **His own moves are attacks of Kind `Own`**: with a `Facing` they are picked as a close slam is, by their own Shape; without, by
  `crystalRex.FarYaw`. What lands is `crystalRex.Tune`, clip seconds times the move's tempo.
- **The breath is six slices of its cone** (`Tune.BREATH_SLICES`), each full and landing as the stream is over it (`BossesCore.BreathAngle`, which the
  client pours by): `EnemyAttacksService.Telegraph`'s `shared` makes them one blow. They lap a hair, or the target he aims at stands on a seam.
- **Shown him late** (`EnemiesService.OnShownLate`), a player is told the crystals and Rows standing (`ShowStanding`).
- **Rows** (crystals standing in the floor) rise inside a warning and sting whoever stands in them; they block nothing.
- **Speed**: `TBoss.Stride` is his walk as a share of his Data's, and every `EBossMoves.Pace` is told times it.
- **An ambush** (`BossService.BeginAmbush`) keeps `Tags.Boss` (some fifteen weapons ask it to know a giant) and has `Tags.Ambush`
  beside it: whatever means "the round's boss is up" skips that tag. `EnemiesService` never lets one die, and keeps who shot it (`AmbushDamage`).
- `tools/lune/bossfight.luau` plays the real thing against made up players: `check` for the order of events, a boss's name for how long it
  lasts and what it costs them.

#### coreGiant (the giants of the great pool, `Server/Utils/coreGiant`; 2026-12-28, headless only: not yet played)

The bosses of waves 40, 60, 80 and 100 for a squad that stays (PlanDeep.md section 2; `DeepCore` says which and when, and nothing
else can bring one: their data is `Enabled = false`). Each design is `Assets/models/Bosses/<Giant>/moves/FIGHT.md`, its rule
`pick.py`, its beats `clips.json`.

- **`GiantCore`'s header is the contract** with the clients (`BossController/Giant`): every move told, what its fields mean, the
  state byte, the bodies that stand. Beats and reaches are its tables, one a giant; both sides hit and draw by its functions
  (`SweepTurn`, `LightTurn`, `CoreLightTurn`, `IsShaded`, `IsBehind`), so change a number there and nowhere else.
- **`BossService` keeps the body and lends its tools** (`coreGiant.Bind`), as for `redQueen` and `crystalRex`. `TEnemyBoss.Giant` names his
  kind; one that has it is stepped by `coreGiant.Step` and by no other boss code: no walk, shield, dive, execution or slow.
  `TEnemy.IsFixed` keeps the crowd's update off him and whatever of his stands.
- **A kind** (`Kinds/Crystal`, `Molten`, `Shattered`, which is The Core too) is `Types.TKind`: what he keeps, a step a frame, how he
  chooses, what answers each line in his health, what a broken body of his does, what a late player is told, what goes with him.
- **Shared**: `Watch` (where each player is and will be, and how long since a blow was laid or landed at them: that wait, not the
  landed one alone, is what moves are picked by, or whoever dodges all is owed for good), `Pick` (a move's worth), `Blows` (warned
  shapes), `Lava` (what lies after a blow), `Ways` (**lava never closes the only way out**: the oldest patch cools first, a new one stays
  out if that is not enough), `Wall` (his body and a prism are gone round by the crowd through `navFoot`, nothing is baked, and
  stop players by a part no ray finds).
- **Blows are `EnemyAttacksService` warnings**, a share of the player's own health (`TEnemyAttack.HealthShare`), but for those no warning
  shape has: the Sweep's band, the Molten Giant's light and rings, the Lock's gaps, The Core's light. The server strikes those itself and
  the client draws them from the move.
- **Parts** (`coreGiant.StandPart`) are bodies of their own with a share of his health: grips, prisms, hands, fingers, slabs. NUKE ALL and
  a mega dap leave them, and only wound him (25% of what he has, twice a super's share).
- **His health lines** hold him by `Components.HealthStop` until his answer to one is over; `HitShare` is 2 while his Heart is bare.
- **The Shattered Giant's hands act each by itself**: `think` picks for them, whatever his body does; whatever a hand has still to do
  hangs on its `Turn` number (`later`), so breaking it undoes all of it. A blow of 55% spares whoever one struck in the last 1.6 s
  (`graceful`).
- **A strip is torn where the map has one** (`DeepCore.Tears`, 67 to 142 studs out), the free one nearest whoever's turn it is: its slabs are
  what is thrown at anybody. The hand flies there and home at `Rip.Speed`, so a far one's `Rip` is told with less than 0 seconds into it.
- **The field is lent** (`coreGiant.BindField`, from `DeepService`): `Burn`, `Flood`, `EndFlood`, `DryFor`, `Tear`. Without it (a harness, a
  map with none) his lava burns on its own clock and no floor is torn.
- **What he costs** (`COST=1` on `giant.luau`: BossService's frame, 600 monsters, four players, lune's native code): 0.007 to 0.025 ms a
  frame, 2 ms at the worst, when the Molten Giant chooses; the Crystal T-Rex 0.003 and 0.06. Rays are not in it.
- **The Core's ending** (`DeepService/TheEnd`, 23.6 s of the game from his last hit): nobody is hurt, nothing pours in
  (`RoundService.SetEnding`, which also holds his wave open), the squad is stood 40 out before him, what is left of the crowd breaks at
  8.8, the flood runs back at 11, and then his wave is over and the rest owed. One taken off by the console has none.
- **`Gaps`**: a ring of the Molten Giant's Meltdown has two gaps 90 degrees or more apart, no longer opposite: the middle of each is
  dry floor from 20 to 70 studs by `DeepService.DryFor`, looked at once as he stands (4 turns a step), and everybody it would strike
  has 0.4 s to spare to one. With no such pair the ring is not told and does not come. Real floors: `giant.luau` with
  `FIELD=.../field/<Map>_2.json`.
- **Whatever of his stands between the eye and the player is seen through** (`coreLava/Engine/Sight`'s limbs, stepped by `Giant`; **to be taken out, the user's word: PlanDeep.md section 10, the code for it waits in the overlay**): his arms are meshes of
  their own (`BoneArmL`, `CrystalArmR`..., split by `rig_fbx.py`), so an arm goes alone, his trunk alone, a loose hand alone, each found by the boxes of its
  bones (`GiantBoxes`, written by `boxes.py`: run both again for a new shape). A write rebuilds his whole cluster (0.5 ms an arm, 1.0 ms all of him on
  this PC), so it is one step to `Sight.CLEAR`, held 0.3 s at least; a hand that cages somebody only to `Sight.COVER`: its fingers are shot at.
- **His sounds** (`Client/Utils/giantSounds`) are a table a giant (`giantCues`): clip, second, name, place, on his effects' clock, with each cue's build
  taken off; what no clip has (his crystal landing, lava out of the floor) is `giantSounds.At`. The Shattered Giant's and The Core's hands are in clips of
  their own, so each has a lane beside his body's (`giantSounds.Hand`); what a lane holds (`IsHeld`, the wake's loop) is let go of as its next clip begins,
  and by a broken-off move, his death and `Clear`. The ground's are `coreLava/Engine/Heard`, on the engine's clock: the eruption, the later stages, the
  tide with its platforms, the floods, and two that have no end of their own (the loose bricks, the lava on the steps), which `Heard.TideEnd` and
  `Heard.Clear` end. A late joiner hears only what is still to come, and the rest of the loose bricks. Their bank is fetched by `warmAssets.Ground`
  as the next ground is made ready. No row, or no line in the bank: silent.
- **Six lamps** with a giant on the map: `Client/Utils/deepLamps` counts his (`coreGiantFx`, `shatteredCore`, `shatteredWake`) and the
  landings beside them, and `coreLava`'s `Air` puts out its farthest for as many in the same frame, then `Glow` its own; the places
  stay free 2 s. A new lamp of a giant's goes on and off by `deepLamps.Turn`.
- **On platforms** (PlanDeep.md section 8: the tide leaves a ring of them round him, `DeepService.Platforms`, lent with `Hold`) every blow is asked
  of `Escape` before it is made: can everybody it finds be on dry floor outside it in time, 0.3 s to see it, 22 studs a second on foot and by jump
  (8.5 studs at most, three quarters of a plain one), 0.6 s to spare by its cells, which is 0.45 by a finer one's. It is asked again as the mark is
  laid, for they have run on since; what then leaves somebody no way goes elsewhere (a crystal into the lava beside them, a
  circle or a leg less) or he waits, and whoever a crystal, a Dive or a Lock's ring would find shut in all the same it leaves alone (`Stuck`). On
  the client the green safe ground (`coreSafe`) lies on the platforms only, and a monster's knock throws straight up, both read from
  `DeepController.Platforms()`. `Escape` cuts the platforms in cells of 2 studs once for each set of them, and walks them from each player (`IsFair`), against a
  light that turns (`IsOutrun`), under his pull (`IsOutPulled`) or to a gap round him (`Gaps`). With no platforms all of it is off and he
  fights as on open floor. What else differs there: his pool drinks up only as far as leaves 45% of the floor (`PoolRises`' `attack` says how
  far, and the client lays it over the tops); one prism a platform, dry floor behind it for its shade, and a Lighthouse only when everybody can be
  in one; a Collapse pulls at 8, 6 or 4.5, the hardest they all get clear of, a Lock at 6 or 4 with its gaps where there is floor in reach; a small
  fist where the big one leaves no way; slabs out of strips already under the lava, none left standing; a Cage opens to dry floor. The
  last two leave holes of lava under their fists and slabs (`wellUp`), which go dark before a Collapse or a Lock (`Lava.CoolAll`). **Whoever
  stands dry off the platforms for `DeepCore.Burst.OUT_SECONDS`** (`DeepService.OutFor`, `Watch.Outs`; within 6 of his floor's height) is aimed at
  first and is left no way out; whoever is in the lava still is, and a ring leaves alone who can reach no floor (`Escape.Lost`).
  **More of them is more of him**: beside a blow at one, lava comes up under others in the same breath (`GiantWell`: `Geysers.Lay` for the first two,
  `geysers` in `Kinds/Shattered`, each asked of `Escape` together with the blow it is beside), slabs drop two or four at once, and his health past
  what every boss gets from a squad is `Kind.Heads` (put on in `coreGiant.Arrive`, by who is on the server then: `TGiant.Party`). The first two send
  lava up again once a blow has struck, while he rests (`Geysers.After`). Two of these never overlap within 1.6 s of each other. A slab nobody could get
  out of comes down beside them or in the lava (`slabSpot`), and nothing of the last two lands within 2 of a hole of theirs. The Core has no Cage in the cave (`CAGELESS`).
- **A giant's death is a story scene** (`StoryScenesCore.GiantFall`, `EStoryScenes` 13 to 16, its numbers in `giantScenes.Fall`), as the T-Rex's and the Queens': the match held, his
  kill, chest and rest once, after it, run out or skipped. `BossIntroService.OnScene` tells the tide before any client: whoever stands where he comes down is moved first, and the
  lava falls back in real time under the held match (`DeepService/Tide`). `TheEnd` is The Core's death with the scenes switched off. A second giant of a kind in one run dies by the plain clip.
- **Where The Core's light stands on platforms** (`RaySpots`): in the lava between them, looked for all over the band 20 to 32 out from him by the platforms' own
  edges, for each set of them. (Until 2026-12-28 it was one ring at 26, every 15 degrees: the clear places there are a few degrees wide, none of the 24 turns met one on
  either map, and he never did it.) Each place, each way round, whole and half, is asked once whether it leaves a way out from every platform
  (`Escape.IsOutrunByAll`, one a step), and only those are used. It is told and over between two levels of the flood (`isBetweenFloods`), his holes go dark first and
  none is made while it turns. A move with no place to go is skipped without a word, so `giant.luau ... check` fails when one of a giant's list is never done in his fights.
- **The islands' stone posts are read off the map's field** (`coreGiant/Posts`, from the flood's level 4 on), never by a ray: the server's boxes for them are unseen
  (`Ground.Raise`) and `sightCast` goes through what is unseen. They are shade from his light, no floor to `Escape`, and a fist keeps 4.5 off them. Without them his
  light has no fair place at all on the last level.
- **What a gun hits of the Crystal Giant is lower while he drinks** (`GiantCore.Crystal.Drink.Pieces`, set with `setAimPieces` by `Kinds/Crystal` and by
  `GiantCrystal` on the clients, from the clip `Drink` until he lets go): his mouth is in the lava then, and his standing cylinders, 24 tall, stopped shots at his hands in
  the empty air over him. Nothing in a Drink counts on his chest or Heart: his health is held at its line, and only his hands (`GiantGrip`) are hit for anything.
- **Nobody sets out through his lava** in `Escape` unless they stand in it: a cell beside them that lies under a hole was taken for a way out of it.
- **`LightPlaces`** (by map and by the flood's level, and the islands' own) is written by `ShatteredGiant/client/light_places.py` out of
  `moves/light.json`, which `ways.py` makes off the map's floor: after a change to either map's floor run both.
- **The last two on the client** (`BossController/GiantShattered`, one code for both kinds; it also holds this client's own player's pull and
  the Lock's warning): his hands are rigs of their own (`GiantHands`), no enemy's; the server's `GiantHand` is only what a shot hits.
  Their clips' roots jump from place to place, so a hand is carried over in the world, after the Animator: the palm goes from where
  it was seen to where the new clip has it, over the ground or down through it. `GiantEnd` is THE END's camera; the HUD, the dark
  and the bars are its own, the seconds `DeepService/TheEnd`'s.
- **From the console**: `wave 40`, `boss due`, then `bossmove <clip>` (the hands': `hunt`, `cage`, `clap`, `rip`, `ray`).

#### BossService (executions)

PlanBosses.md has the design. A player any enemy's blow kills while a boss is up is not burst: the boss claims the body
(`CharacterService.Claim`: a revive of them meanwhile is the scene's to answer, and the wipe waits), goes to it, plays
its scene, and settles the ending a little before the clips' trigger; a revive asked for by then is the escape.
A player killed while it finishes somebody else is claimed too and waits in `TBoss.Queue`, taken in turn as each
scene ends; a revive of a body waiting is a plain one from where it crawled to.

- **The body is awake meanwhile.** Killed by the boss's own blow at arm's length, it is first thrown clear (onto floor
  the boss can walk a straight line to); it goes down on its front and crawls away, where `BossesCore.CrawlDistance`
  says it is on both sides. A boss with a snare (`TEnemyExecution.Snare`, the Spider Queen) nets it from where it
  stands and hauls it in on a line instead of going to it.
- Every client plays the scene in `BossController/Execution` on a copy of the body, carried by the rig's `Victim` bone
  from the scene's start. The player being finished watches from before their body, looking back at the boss, then
  through `BossesCore.EXECUTION_SHOTS` on `Client/Utils/cameraPath`; the whole match slows on the scene's beats
  (`BossesCore.EXECUTION_SLOW`, the match's TimeScale through `TimeService.SlowMotion`, so every player sees it).
- Scene cameras are picked from rendered variants first: `Assets/models/Bosses/execution_variants.py` replays the ror
  recording through any camera with the game's shakes (Animations.md section 21).
- `CharacterService.OnCharacterDied` carries the enemy whose blow it was and fires BEFORE the health that downs the body
  is sent, so a listener's word reaches clients first; anything that must run after every listener (the wipe check) is
  deferred. Console: `execute`, then `revive` before the Queen lets her web go.
- **No head comes off a body** (2026-12-27, VFX.md 142): the Queen winds the body in a cocoon and bursts it on the floor, its bricks cut ahead under the silk (`reviveFx.Cut`).

**A scene's camera sees past what stands in it** (`Client/Utils/clearView`, stepped by the intro and the execution): for
that client only, enemies, other avatars, the arena's smaller pieces and the crater a body was killed in are faded out
of the shot, and the eye comes in front of a wall (`BossesCore.IsViewWall`) or the scene's floor. It writes
`LocalTransparencyModifier`, never `Transparency`, which other code owns. The server picks the place first
(`BossesCore.ShotsBlocked`: an intro's stage, the side a boss stands on for an execution). Effect pieces live outside
`Workspace.Arena` and no query finds them: one big enough to stand in a shot is listed to it the way
`brokenFloor.Standing` lists its slabs. A new scene camera steps a view of its own.

**The T-Rex rises out of the Fossil Dig's heap** (2026-12-18; Models.md 121, Animations.md 16): where the arena holds
`TRexFossil` (`BossesCore.FindHeap`), a boss with a `Boss.Rebuild` skips `PickStage` and stands at
`BossesCore.HeapStage` (the heap's `Bone` part times `HEAP_ROOT`, measured in Studio on the clip), the Intro event says
so (its last field), the server holds the match for the Rebuild's `IntroSeconds` (its `Still` included) and throws
whoever stands within 2 studs of the heap's footprint 6 studs past its nearest edge with floor (`Bosses.ThrownClear`:
the client owns its body, so its own client flies it on the crystal's first beat while the match is held, its gravity
0). `BossIntroController` opens on black (the body arrives standing over the heap), plays `Rebuild` held on its first
frame for `Still`, hides the heap under the black, and throws `REBUILD`'s beats, then the Intro's roar 1.75 s earlier
(`trexRoar`, `REBUILD_SHIFT`); its shots are `BossesCore.REBUILD_SHOTS`. Between bosses it steps `Utils/fossilHeap`:
the crystal's Color, EmissiveStrength and a light follow the way while the boss to come rises out of it, a heartbeat
in it, and the bones shiver (a rigid jolt of the two parts) only while it is in view within 150 studs; it is hidden
while such a boss is in the match and laid back once he has been gone 15 s and it is out of view (90 s at most).

#### CharacterService

ECS health (the Humanoid only mirrors it), regeneration, no auto-respawn, and the InstanceId handshake (announced,
acknowledged by every client, then registered).

- **The hurt window**: after a blow, 0.35 s in which only a harder one lands, for what it is over the hardest so far. A
  crowd costs its hardest blow a window, and a scratch never shields a body from a boss's.
- **The shield** (`CharacterService.Shield`, the abilities' `TField.Shield`): no blow lands for some seconds of game
  time (a pause holds it, the longer one wins, a new run clears it; `Kill` ignores it). Given for 3 s to everybody standing once a boss's intro lets the match go
  (`BossIntroService.Tune.SHIELD_SECONDS`), 3 s to a revived body once it is let go (`REVIVE_SHIELD_SECONDS`, after the
  2.1 s hold), and by the ultimates that commit their caster: Doomsday through its charge and 1 s into the ray, Frenzy
  through the leap and 0.75 s past the landing, Midnight Ride through the mount and the dismount and 0.5 s past each.
  An ultimate the caster moves freely through (Orbital Cannon, Awakening, Overgrowth) has none. Nothing draws it yet.
- **Avatars** are loaded by `GlobalServer.Utils.loadCharacter`: R6 from the place's avatar type, the player's own
  avatar whole (packages, head, accessories; `fitBody` clears only a picked head shape). **Each client draws a body part
  as R6's own only while a worn piece sits on it** (`equipmentPieces.CoverAvatar`'s `plainParts`, from every look's
  attachments, covering or not): a package's CharacterMesh moves into the body's `OwnParts` folder, and a head measured
  bigger than the round one (`GlobalShared.Utils.headFit`, by the mesh it draws, measured the first time a head piece
  goes on it) is drawn round, its face lost, under a head piece. A copy of a body carries `OwnParts`, so `Strip` puts them back. The head is **their face**: never set
  `Head` to 0 for everybody or strip the rest of the description.

#### CreaturesService and CreaturesController (the cave family's own moves, 2026-12-24)

What nine monsters do past a plain attack (PlanEnemies.md, "Infested"), a kind each on both sides (`Kinds/*`, picked by enemy id). They walk, are hurt and
die as the crowd does; `CreaturesService/init` hands a kind its bodies' `Spawned`, `MayStart`, `Started`, `Hurt`, `Dying`, `Removing` and steps it on the enemy
clock (`EnemiesService.BindCreatures`, `EnemyMovementService.BindOwnMoves`: both are required by it, so they are given their answers). What kinds share is
`Shared` (who stands near, a hurt, a knock, a look for walls, open floor, a share of damage that several may lay on one body).

- **State and acts**: `EnemiesService.SetState(entity, 0 to 255)` is sent at once (`Enemies.Acted`, act State) and again in `Enemies.Added`'s form to whoever is
  shown the body later; `EnemiesService.Act` is a moment. One event for all of it (it took the old `Burrowed`'s id).
- **Under the floor** (the Rock Worm): `Tags.Submerged`, out of the hash, immune, moved by its own kind down the player's flowfield; never more than 7.5 s, two
  digging at a time on the whole map, never a plug in a narrow way (`Shared.SetPassable`). The rest hunt with no trail over them, come up 22 to 36 studs off where
  their mouth sees the player and throw rocks (`wormTune.THROW`) until that player is out of range.
- **The eggs** (the Nest Walker) on its back are its model's. It throws one toward the nearest player every 7 s, four in its life (`ECreatureActs.EggThrown`), and
  three Cave Scorpions leap out; one not open yet goes with it when it dies. Its egg and the worm's rock are one kept part each on an arc (`Client/Utils/lobbedBlock`).
- **The drag** (the Bent Miner) is laid on by the player's own client in small steps, never `Bosses.Knocked`, which would put them in freefall each heave.
- **Fewer at once**: `TEnemy.MostAlive` through `EnemiesService.Room`, asked by the waves' draws and the crystals mission's.

#### EnemiesService, AOIService, EnemyAttacksService

- **EnemiesService**: spawn / damage / kill / remove, `DamageMultiple` / `KillMultiple` (one event per volley per
  player), immunity, the stagger, the boss bar. Events go only to the body's AOI subscribers.
- **AOIService**: per-player area-of-interest subscriptions and camera state. A client only ever holds rows and rigs for
  enemies it has been shown.
- **EnemyAttacksService** + **TelegraphCore**: every non-melee enemy attack. The ground warning is the hitbox (a Circle,
  Ring, Cone or Line over its FOOTPRINT: the nav nodes flooded from the floor under its centre through step-sized links,
  so it runs up a stair but never onto a deck over it, off a ledge or through a wall). Both sides flood the same grid,
  so `TelegraphController` draws exactly what hits. The look is `GlobalClient/Utils/floorWarning` (CLAUDE.md: player
  warnings use it too).

#### WeaponService

**WeaponService** + **GunsCore**: guns (`Data/Weapons`; models in `ReplicatedStorage.Models.Guns` from
`Assets/models/Guns`). A gun is a Tool built from its model (`GlobalServer.Utils.buildGunTool`). A second gun in a
loadout tier needs a `Price` above 0 (the free one is the tier's starter). Console: `weapon hold <name>` swaps the
weapon.

- **The shot.** The client sends only its aim point and whether the aim is held (`Weapons.Fire`; held, the cone is
  `GunsCore.SpreadDeg`'s focused one). The server shoots from the character's head with its own seed and spread, tests
  the arena and the enemies' aim shapes (`GunsCore.RayCylinder` over the spatial hash; no rewind yet,
  `GunsCore.Tune.LAG_PAD` instead) and pays one `DamageMultiple` per damage figure. Bullets can go on through bodies
  (`TGun.Pierce`; a body a pellet pulverizes costs it no pierce, `GunsCore.Tune.OVERKILL_PIERCE_KEEP`) and a shot can
  shove survivors (`TGun.Knockback`, `EnemyMovementService.Push`). A trigger pull is a crit now and then
  (`GunsCore.Tune.CRIT_*`: double damage, its flag on `Enemies.DamagedMultiple` / `KilledMultiple`, drawn as
  `enemyImpacts`' Crit and a Crit number).
- **A shot is a line from the head, not the camera's**: the point under the crosshair, shot from the head, climbs over
  the bodies behind or digs into the floor, so every gun's shot is lined up on the client (`GunsCore.LineUp`: still
  into the aimed body, through as many as its pierce allows, past floors and ledges, judged with the server's pad), and
  tracers are the head's line drawn from the muzzle.
- **Client**: `WeaponController` (trigger, tracers, flash, sound, kick; holding a gun, the body faces the aim with the
  cursor free too; the focus while the right mouse button or L2 is held, which everything else reads: Viewmodel.md
  section 9), `BodyPoseController` (every R6 body's sprung lean, legs turned toward the walk, a backwards walk clip when
  backpedalling, an armed body's arms and torso on its aim; others' aim relayed by `Weapons.Aims` from the camera
  sync), `ViewmodelController` (first person; Viewmodel.md is how to add or fix a gun's hold and measure it for the
  back).
- **Moving pieces.** A model's child Models named in `GunsCore.PIECES` each move on a Weld of their own: `Spin` turns
  while the gun fires (and, cold, while its holder focuses: `Client/Utils/gunSpin`, the Starter Minigun), the others
  work on each shot (`Client/Utils/gunAction`: a slide, a bolt, a hammer, a revolver's cylinder, a pump, a
  break-action's barrels, a recoiling barrel), going where the piece's own `Pivot` and `Peak` attachments say, the left
  hand with a piece it holds (`TGun.LeftHandOn`). **Every gun heats**: `gunSpin` raises the emissive mask on the front
  of its barrel the longer it fires.
- A gun whose texture is pixel art at its own size has `ResampleMode = Pixelated` in its model file (its builder
  writes it; every copy is a clone of the model). A model says where its shot leaves and its casing
  with `Muzzle` and `Port` attachments. A new gun model: Models.md section 20 (a pack gun: one entry in
  `GunSources/BlockyPack/guns.py`), 18 and 21 (a new gun in the pack's style), 19 (the hand-painted pack).
- **A skin** is the gun's own record with another model's look (`TGun.Skins`, `GunsCore.Look`; owned and picked per
  player in `TProfile.Loadout.SkinsOwned` and `Skins`, on the weapons screen's skin strip). Only the donors' gold is one
  today: the Minigun's "Stylized" (the Heavy Minigun) was taken out on 2026-12-30. Its Tool is named `<gun> (<skin>)` so clients find its grips and kit
  (`GunsCore.FromToolName`), and its own `FlashOffset` and `CasingPort` say where its flash sits and its casing leaves.
- **Effects and sounds from data**: `gunFx.KitFor` (VFX.md 46) works a gun's effects out of its data. Every gun's shot
  is its `TGun.Sound` bag under `Sounds.Guns`; a spell plays none of it: its own controller plays its sounds
  (`EyeBookController` and `eyeBookFx`, `Sounds.Guns.EyeBook`). The book's eye is alive in every copy of it: whoever stands
  one that is not a held Tool calls `shownBooks.Track(model)` (`GlobalClient/Utils`, by the PlayerScripts path). A player's area blow is dealt a little past and ahead of
  what is drawn (the Boombox's `BoomboxCore.Tune.GRACE`, VFX.md 30).
- **Spells and posed tools.** A gun that fires no bullet names its spell (`TGun.Spell`): its shots are dealt by
  `WeaponService/Spells/<name>` (one module a `TGunSpell`, the Eye Book's `Eye`, the Spatula's swing `Smack`), drawn by
  the caster its controller puts in `WeaponController.SpellCasters`; every other gun is data alone. A spell's aim passes
  over a body an eye already up will burst on (`WeaponController`'s `spellPoint`; the balance tool aims the same,
  Balance.md section 3). A tool that poses itself (the book, the Spatula) is drawn in first person by
  `ViewmodelController` through its hold's Poser (`Posers`), never a view of its own (Viewmodel.md sections 4 and 11).
- **The plain melee weapons** (Hold and Spell `"Swing"`: the Knight Sword, the Mace, the Spear; 2026-12-30). A weapon is DATA (`TGun.Swing`: its Shape `Arc`, `Circle` or `Line`, Reach, Width, HitAfter), a spec of keys
  (`Client/Utils/meleeKinds/<ModelName>`, played by `meleeMotion`: both views, the hold, the view's kick, its sounds' times) and a kit (`Client/Utils/meleeFx/<ModelName>`, one instance a holder: `New`, `Swing`, `Blow`, `Bite`, `Step`, `Destroy`,
  and `EndFrame` once a frame; templates `Effects.<ModelName>Fx`). `MeleeCore` says who is hit and when (`At`), for the server (`Spells/Swing`), the range and the client alike; `MeleeController` holds, swings, draws and sounds them, and
  holds the swing a moment on a body (`Feel.Stop`). **A blow lands where its holder stands and faces THEN, never where they pressed** (`MeleeCore.Stand`, both sides; the Double Axe's slam too: at a walk of 22 the Mace's
  0.42 s left it 9 studs behind). The server's copy of a walking player trails 0.14 s at any ping, so it strikes from `GlobalServer/Utils/strikeStand` (feet, way and head; measured: within 2 studs of the player's own screen at 0 and at 400 ms there and back). First person's shoulders move with the chest (a Poser's fourth and fifth values); the body's step, tilt and stride go through `BodyPoseController.AddSwing`, which any number of controllers can join;
  the view is thrown by `viewPunch.Blow`. **A new one**: its data, a spec, a kit, `KINDS` in `MeleeController`, `OWN_HOLDS`, `warmAssets.GUN_EXTRAS`, `LoanerCore.ROWS`, `ShardsCore.GUN_KINDS`, its model's way (PackRemade/NIGHT.md), sounds in `Sounds.Guns.<ModelName>`.
- **The special melee weapons** (Hold and Spell `"Special"`: the Yo-Yo, the Boxing Gloves, the Frying Pan, the Katana, the Vacuum, the Lawn Mower, the Jackhammer, the Scythe; 2026-12-30; the Dragon Claw 2026-12-31). Each has a RULE of its own,
  `GlobalShared/Core/MeleeRules/<ModelName>` (`Cast`, `Step`, `Reach`, `Wait`, on the bodies `MeleeField` hands it), and that one file deals it everywhere: the match (`Spells/Special`), the range (`rangeSpecials`), and the tools (`tools/lune/specials.luau`
  for `crowd` and `score`; `specials_server.luau` plays each on the real service). What a rule must show goes out as `SpecialMelee.Told` (the Meta network: the match's own is full). The client: `SpecialMeleeController` over `meleeKinds/<ModelName>` (the hold, the
  pieces, the sounds' times, its loops) with a `...Motion` module for how it moves, and `meleeFx/<ModelName>` on `Effects.<ModelName>Fx`. How a body it kills leaves is the weapon's to say (`launches.Ask`: thrown, burst on the spot, swallowed), and one that hurts many
  times a second throws no hit bricks (`launches.IsQuiet`). A big move is asked for by the client (`WeaponController.SpecialAsks`) and granted by the rule on its own count. A loop starts at a random place in itself (`Beat`: on one of its beats); takes that are steps
  (the Scythe's cells) say `Steps`. **A new one**: its rule, spec, motion, kit and data, `PIECES` in `GunsCore` for its moving parts, and the plain ones' list above. One worn on the arm (the Claw, `clawMotion`) gives the first person's arm its own turn (`ArmRoll`, the sixth value of a `ViewmodelController.Posers` pose), or the sleeve lies level while the hand rolls. The sources, films and notes: `Assets/effects/melee/specials/`.
- **Melee.** A melee weapon (Hold "Melee", the Spatula) has a `Tip`, not a Muzzle, and poses itself
  (`SpatulaController`, `ViewmodelController.Posers`); the bodies it kills fly the server's flights through
  `Client/Utils/launches` (Models.md 26, VFX.md 52). Its first person is keyed on the screen on the swing's own clock,
  never the body's pose seen from the eye (the Double Axe's `axeMotion` `VIEW_KEYS`: Viewmodel.md section 20). A pose
  for rigid R6 arms is searched for numerically before it is keyed (`GunSources/DoubleAxe/hold/slam_plan.py`,
  Animations.md 31).
- **Smart area aim** (`AreaAimCore`, the user's, 2026-12-05: "the most smart aim it can be"): every gun with a
  `SplashRadius` but the Boombox and the Eye Book, and Potion Toss, is sent at the body near the crosshair whose burst
  reaches the most bodies, counted where the shot really bursts: a straight one on the first body in its way, a lobbed
  gun's along its own flight (`GunsCore.Lob`: the grenade's and the flask's are all but straight, so one sent over the
  front row burst on it and reached 6 of the 9 it was counted for). The body under the crosshair stays in the burst and
  a spot nearer the aim wins a tie (`tools/lune/areaaim.luau`). A heal never moves off a teammate the crosshair is on.
- **A shot that flies** (`TGun.ProjectileSpeed`, the Rocket Launcher) is dealt where it stops when it gets there, on the
  beat its clients' `gunFx` lands it; a kit with a `Blast` throws what it kills out of it (`Client/Utils/blasts`).
- **A lobbed one** (`TGun.Lob`, the Grenade Launcher) comes down on the aim on an arc `GunsCore.Lob` traces on every
  side with that side's own cast: a body stops it, the arena bounces it once, then it blows (VFX.md 48). Its sounds are
  data: `TGun.FlightSound` rides the shot until it lands and `BlastSound` plays where it lands (`gunFx`), and
  `CycleDelay` times a `CycleSound` whose piece lands at another moment than the pump's.
- **A bolt that sticks** (`TGun.Stick`, the Hand Crossbow) is a shot that flies and joins its shooter's stack in the
  body it stops in; the stack blows a fuse after its first bolt (`CrossbowCore`), every client counting the same bolts
  (`Client/Utils/boltFx`); its seven pieces are posed together by `Client/Utils/crossbowAction` (Animations.md 28).
- **The Flare Gun**: a flying shot with no blast sticks in the body it stops in and is dealt to it. Its Burn mark's
  `Catch` and `Spread` make the fire travel (DebuffsService: lit before the blow, so a body the blow kills passes it
  on, caught by bodies pressed against a burning one each tick, always the same fire with the time it has left), each
  catch and pass told as a `DebuffBurst` of Burn and drawn by `Client/Utils/flareFx`. Its barrel, shell and ring are
  posed by `Client/Utils/flareAction` (Animations.md 43); its sounds are `Client/Utils/flareSounds` on flareFx's hooks
  (flareFx plays none), the shot and its cycle the data's `Sound` and `CycleSound`.
- **A shot that charges** (`TGun.Charge`, the Freeze Ray) fires as its charge ends: WeaponController begins it while the
  trigger is held and the shot is that close to allowed, fizzles it if let go, and tells the server (`Weapons.Charge`, a
  cosmetic relay to `Weapons.Charging`) so everybody draws it; its rate is still `FireInterval`.
- **The Freeze Ray's chill**: drawn as a ray by `Client/Utils/freezeFx` (VFX.md 79), which also draws every chilled body
  as far frozen as it is (the level rides `Debuffed`), its ice case once frozen through, and its shatter: a body killed
  frozen through comes apart (EnemiesController and RangeController ask `freezeFx.IsFrozen`). Its sounds are
  `Client/Utils/freezeSounds` on freezeFx's hooks: the charge rides the gun and is cut where freezeFx ends the charge
  (`OnChargeEnd`: the shot, the fizzle), the shot is the data's `Sound`.
- **The Harpoon Gun** (`TGun.Spell` "Harpoon", the one spell carried in a gun hold; it kicks as a rifle): every body on
  its line takes the shot as the tip reaches it and the first few that live are carried on the shaft
  (`EnemyMovementService.Carry`; every client draws them on it through `Bodies.Drive`) to where it stops, where it
  slams. Every client is told the line's bodies (`Weapons.Harpooned`) and times the flight from `HarpoonCore`
  (`HarpoonController`, `harpoonFx`, the gun's pieces `harpoonAction`, its sounds `harpoonSounds` on harpoonFx's hooks).
  One is out at a time: the trigger (`WeaponController.SpellReady`) and the server both wait for it to be home
  (`HarpoonCore.HomeAfter`). A carried body moves up to `enemiesUpdate`'s `CARRIED_SPEED_CAP` (150), not a walk's 50.
- **The Shark Launcher** (`TGun.Spell` "Shark"): a flight every side traces itself from the shot (`SharkCore.Run` over
  its own arena, from `Weapons.Sharked`'s head and aim): a little up out of the muzzle, slowing, growing as it flies and
  biting harder the bigger it is (`SharkCore.Growth`, `Power`), then one smooth arc down nose first into the ground,
  its nose on the curve's eased heading (`SharkCore.At`: never a pitch in a step), timed by `SharkCore.Flown`. Stopped
  by a wall, its nose goes on into the wall's face (`TRun.WallAt`) and its water bursts off the wall too; its bite is
  still dealt on the floor under it. It bites what it flies through as it gets there, its dive bites and throws a
  shockwave on `SharkCore`'s beat, then it is gone under the ground; its smart aim weighs spots as one that comes down
  on its spot.
- **The Frog Launcher** (`TGun.Spell` "Frog"): the toad hops. The server plans every shot's landings from its bodies
  (`FrogCore.Plan`: four, each on a body it has not landed on, further from its shooter, where the splash reaches the
  most) and tells every client (`Weapons.Frogged`), which draws it onto each body as it draws that body
  (`FrogController`, `frogFx`); the shooter's own leaves on a plan of its own and takes the server's when it comes. The
  launcher's toad, toadstool ram and charge are `Client/Utils/frogAction`; its sounds `frogSounds`, silent until its
  bank ships.
- **The Boulder** (`TGun.Spell` "Boulder"): each throw bigger than the last up to the 8th (`BoulderCore.STAGES`), going
  through its stage's first bodies and bursting in the next. The rock is drawn by `Client/Utils/boulderFx` from the
  model's own pieces (formed out of stones torn from the floor, thrown, burst back into them) with the Gargoyle's kit,
  floating over the open hand on a spring of its own (`boulderMotion`). **A timed press**: the first press that goes
  down while the rock forms is judged by the client (`BoulderCore.Judge`; `WeaponController.Press`, `OnPress`); inside
  the window the rock rushes whole and is thrown `SNAP_SECONDS` later, bigger, its `Weapons.Fire` flag saying so (a
  held trigger never does), and the server judges that throw again from when it took the last (the ping falls out). A
  spell's `Weapons.Shot` flag carries the server's word on it.

#### AbilityService (classes)

**AbilityService** + **AbilitiesCore**: classes (`Data/Classes`, two abilities and an ultimate each, listed from
`Data/Abilities`; everybody is Human until a class is picked, `TProfile.SelectedClass`). The client sends a slot and its
aim (`Abilities.Cast`); cooldowns, the ultimate's meter (kills, never time) and every effect are the server's. What a kill charges is
`RoundCore.GetUltimateCharge`'s: 1 for an ability's (dealt through the field's `Damage` or `DamageOne`, which
`abilitiesArena` marks), half for any other (a gun's, a relic's, a trick's), each less in later waves as kills come faster
(Balance.md section 15, "The ultimate's charge"). Console:
`ult` fills the meter. PlanAbilities.md has each class's design.

- **Kinds**: one module a `TAbilityKind` in `AbilityService/Kinds` and one in `AbilityController/Kinds` (the contracts
  are each folder's `Types.luau`), so any class or a mode dealing abilities at random plays any ability from its data. A
  new behaviour is a new kind, a module on each side, its line in both `KINDS` tables, and its family in
  `GlobalClient/Utils/warmAssets`, which fetches a class's models, clips, kits and sounds as it becomes someone's, and
  in a run each player's held gun and the next on their ladder (a clip played before it is fetched stands still for
  about a second; PreloadAsync skips a
  SurfaceAppearance and may drop what is not in the scene, so each model also gets a copy put in the scene, parked;
  it fails on audio, so each Sound is started muted where it stands: Sounds.md, "A sound is fetched by playing it").
  It also fetches what each place plays anyone (`PLACES`), each worn trick's sounds and kits, the run's events in play
  (the running one and the one the server drew to come next, `Events.InPlay`: `EVENTS`) and the next boss's bank and
  kits. Each is a group let go once it is past (a gun climbed past, an event over, a boss fallen), and what a held
  group has lost is fetched again at each wave's countdown (`Refresh`). A Sound comes with no id until `SoundsCore` wakes
  it (a warm, a lookup or a play): with ids the engine fetched every Sound in the DataModel at the join
  (performance/load-2026-12-13).
  One that only changes numbers is a data file. A class passive that does something is a kind too
  (`TClassPassive.Kind`, `Passives/` on both sides).
- **The Human's**: a Decoy is a lure (`EnemyMovementService.SetLure`: a target with its own flowfield that bodies in its
  reach prefer to any player); foam holds a body and makes it `Components.Brittle`; the Orbital Cannon lands where
  aimed, then goes after the nearest boss in its reach or the thickest crowd at a capped speed, and overkills what it
  touches. Client: `AbilityController` and its kinds over `Utils/decoyFx`, `foamFx`, `orbitalFx`.
  A thrown Decoy is the inflatable doll (`ReplicatedStorage.Models.Decoy`, Studio-owned in all three places,
  Models.md 106), a block one standing in while it is missing. It stands in one of eleven poses, two of them dances (`Utils/decoyPose`, Animations.md 60), picked from
  its decoy id so every client shows the same one and two throws in a row differ: no network change.
  **What it did is marked over the heads, for its thrower alone** (2026-12-25): a pink "!" over each monster it fooled, nearest
  the doll first and never two at once (`Utils/decoyMarks`: 10 at most, 4 on the lowest graphics, 0.09 s apart), and NOT FOOLED
  over a boss that ignores it. The server says who (`Abilities.DecoySeen`, unreliable): the bodies whose target the lure was in
  the crowd's first step with it (`SetLure`'s `onSeen`, `tick.Watched`), and `BossService.Unfooled`, a boss behind its shield or
  wise to decoys for longer than the doll stands. Drawn by `DamageNumbersController.ShowMark` on the numbers' own labels, with
  damage numbers off too. A story's doll (`Decoy.Keep`) marks nobody. Film: `Assets/effects/decoymarks/preview.sh Crowd|Boss`.
- **A kind that picks a body aimed at** sends the point on the body the crosshair is on (`WeaponController.AimOnBody`,
  through the kind's `AimAt`), never the first body along the head's line (a camera above sees past the one in front:
  Potion Toss).
- **The Slime and the Dragon** (2026-12-31; PlanAbilities.md; events on the third network, `NetworkClasses`: the main one is full):
  - Slime Ball and Bounce Pad: `Kinds/SlimeBall`, `Kinds/BouncePad` on both sides, thrown bodies through `Falls`, looks in `slimeFx`, `slimeBallFx` and `slimeModels` (VFX.md 152; checks `slime`, `fling`). Giant Slime: VFX.md 147, `giantSlimeMotion`; while ridden the Slime Ball leaves its mouth twice (`Empower`).
  - What it holds is in `AbilityService/Swallowed`: no ball, pad, charge, bite or other slime takes it. Past the four seen, its bodies are put by on every client (`Bodies.Stow`: no clip, nothing written) and made ready again as it swells. Its rider's client drops a ride the server never answered (`CONFIRM`).
  - Fire Breath, Fire Tornado and the passive Wildfire share `Fires` (who burns, how it passes on) and `dragonFireFx` (VFX.md 149; `Mouths[characterId]` is where a dragon's own flame leaves).
  - The Dragon is level 250's prize or the bundle's, never for Gems (`TClass.LevelPrize`, `ClassesService.Buy` refuses it); who owns it at 250 gets 40,000 Gems.
  - A bundle whose pass is not made (id 0) shows and sells nowhere on live servers, and its gun is kept out of every other door by `ShopCore.IsGunHeldBack` (`tools/lune/unmade.luau`).
- **Dragon Form** (VFX.md 148; numbers and the timeline both sides use in `Shared/Core/DragonFormCore`, check `tools/lune/dragonform.luau`):
  - The caster's own client flies their root along the arc, through the pass and down (`Kinds/DragonForm`, `Steer`), lower under a roof and down early before a wall or the map's edge; the server follows the
    root, deals, and brings it down by its own clock from a client that says nothing. `AbilityService/Form` says who is one: `bodyWatch` rests a body aloft, `WeaponService` takes no shot from it, a tornado starts further ahead.
  - The root is not the dragon: it walks where the dragon's feet can take it (`dragonBody:Step` gives the speed and the way it faces), its head 13 studs ahead kept out of walls.
  - `Moved` goes out ten times a second, unreliable, and is all a late joiner needs; `Leapt`, `Landed` and `Ended` are the big moments.
  - The Fire Breath's key, the ultimate's and the fire button all breathe (`Local.TakesPress`). The view is `CameraController.Ride`: out of first person and back in after.
- **The Minotaur's** (VFX.md 66, its look since 2026-12-17 105; numbers in `Shared/Core/BullRushCore`, `GhostAxeCore`, `FrenzyCore`):
  - Bull Rush carries a heap ahead of the charger (`EnemyMovementService.Carry`; every client draws it on the horns
    through `EnemiesController.Drive`) and dumps it with a roar's shockwave (at once, skidding, when pressed again: a
    kind's `Recast`), or slams it against a wall found ahead along its real heading as it closes, a step over the floor
    (`BullRushCore.WallAhead`: a counter is a wall, a stair is not), never once it has stuck. The caster's client
    claims the wall a round trip plus the slam's flight ahead (`BullRushWall`, with its seconds to contact), the server
    grants it when it finds the wall too and says when it lands (`BullRushEnded`'s last value), and the caster's client
    throws the slam so it lands just before its body meets the wall (0.03 s at 0 and 200 ms of ping, measured).
  - The Ghost Axe grows in three jumps and comes down on a second press (a kind's `Recast`; its client asks for the
    press itself after the last jump, `Wants`).
  - Frenzy's body is grown by every client itself (`GlobalClient/Utils/bodyScale`) and it boosts the other abilities
    through the leaf `AbilityService/Empower`, which no kind reads another for; its weapon boost is `TEmpower.Passives`
    (Damage and Area).
- **The Lich's** (VFX.md 67; numbers in `Shared/Core/LichCore`):
  - Every Lich glides instead of walking (`BodyPoseController/Glide`, switched on by the Doom passive's client for every
    body whose Movement look is Glide, the Lich bundle's: a pose only, read off the root's motion; Animations.md 40).
    Its soul fire is the Lich Aura, an aura cosmetic the Lich bundle gives.
  - The Lich Crown floats over the head (a head look the class comes with, `EquipmentWearController/Crown`): it rides
    the root, all in the root's space (the hat point read down the joints, a small trail and lean from the body's eased
    velocity), never a chase through the world, which lagged and snapped. The Lich's kinds and passive call
    `EquipmentWearController.CrownCue`, and every kill's soul flies into it (VFX.md 72).
  - The Doom passive holds a curse on the toughest body near its Lich (`DebuffsService.HoldCurse`: set, never stacked);
    the Doomed are a leaf (`AbilityService/Doomed`). The marked body dies into a pile of bones (two for a Grasp's kill).
  - Corpse Lance's ring is dealt first: a spike under each of the `Blows` nearest bodies within `BlastRadius` of its Lich,
    each as the ring reaches it (`LichCore.RingDelay`, the client drawing it on the same clock), thrown up, shoved
    out and staggered (`TField.Calm` and `Slow` for `RING_HOLD`). Then its spikes come up out of a crater in the floor over the crowd's heads and dive through their bodies into
    the floor (another crater): the Lich's own `LichCore.Lance.OWN` out of the floor before it every cast, and on top
    of them two from every pile of bones on the field, however far, hunting round the Lich and round each pile
    (`AbilityService/Corpses`; where a body merely died is not kept: nothing
    is drawn there); each spike is dealt as it lands. One `CorpseLanced` carries the ring and the volley.
  - The Grasp of the Grave's hand is moved by the server and steered as it slides, never turned standing
    (`LichCore.GraspSteer`, shared with its film: a crowd nearer than its palm lands is ploughed past and come back
    round onto in an arc). It hurts and shoves what its forearm ploughs through, topples onto its crowd as it slides on,
    one motion that never stops (`LichCore.GraspSlid`), and pulls what its palm kills under on each client
    (`Client/Utils/sinks`, read by EnemiesController as `blasts` is).
  - Doomsday's two guards rise either side of their Lich, out of the ray's way, then hunt on their own once each is up
    (`LichCore.GuardGoes`; the server moves them: `DoomsdayGuardsMoved`), never into another guard or the burning ray
    nor onto another's crowd while there is another, and strike for it (`LichCore.BLOWS`). They cannot be hurt, flinch
    when an enemy's warned blow lands on them (`doomsdayFx.Struck`) and die one after another at the end
    (`LichCore.GuardEnd`, Animations.md 38).
  - Its ray is aimed by its caster's client (`Wants`, which asks again while it burns): steered as a heavy thing
    (`LichCore.RaySteer`), its far part bending after its near part (`LichCore.RayPoint`); it burns a wall as the Laser
    Cannon's beam does, runs level to the first wall and has no warning on the floor: its charge is its warning
    (`Client/Utils/doomRayFx`: magic circles, a ball filling with streaks, then the Laser Cannon's ribbons). It empowers
    one kind only (`TEmpower.Kinds`).
  - Drawn by `Client/Utils/lichFx` and the modules over it. Its models are rigs of rigid pieces posed by code
    (`lichFx.NewRig`, `lichRigs`: Animations.md 36) but the giant skeleton, one skinned mesh on clips
    (`LichCore.GUARD_CLIPS`); all of them are `Models.Lich` (`Assets/models/Abilities/Lich/build.sh`).
- **The Witch's** (VFX.md 70; numbers in `Shared/Core/WitchCore`):
  - Potion Toss lobs the Healing Potion onto a teammate's chest (or the Witch's own when she aims at her feet, a hurt
    structure under the crosshair, or with none of those a monster near it: players first), following them. Its splash
    heals every player and structure round where it smashes by how near (`WitchCore.SplashHeal`) and burns the monsters
    there; its ribbon rides a carrier that does not tumble.
  - The Cauldron falls, boils, heals its ring (players and structures) and spits monsters out past it.
  - **A body whose Movement look is Broom Ride rides the Broom all the time, drawn only** (the Witch bundle's; a broom
    on the back fought the guns carried there). Her body walks, jumps and is hit as any other, and every client seats it
    astride (`BodyPoseController.Seat`: the thighs lifted on the hips' C0, the walk taken off the legs' Transform) and
    carries it in the broom's hover (`BodyPoseController.SeatOf` = `rideFx.SeatPose`: a lift, a bob, a bank into turns
    and a pitch into climbs about the seat, worked out once a frame for the body and the broom alike, the seated body's
    only lean; an idle of its own and, holding nothing, both hands on the stick through `Aim.Grip`). Its legs and the
    broom still turn toward the walk as legs on foot do; a jump is a hop of the broom.
  - Her steps are hushed (`FootstepsController.Hush`) and **replaced by the broom's own sound**: a hover loop whose
    Volume and PlaybackSpeed follow her speed (silent standing), no cue on a turn (its swoosh was taken out,
    2026-12-09), played by `Kinds/MidnightRide` off `rideFx.Motion` ("the broom has no steps": never a footstep cue).
    A kind's loop (the Cauldron's bubbling, the ride's flight) is `AbilityController/Cues.Loop`, stopped by
    `Cues.FadeOut`, never cut (Sounds.md, the Witch class).
  - Her body going down throws the broom (`rideFx.Throw`: it tumbles, clatters and lies there) and her next body, once
    shown, calls it back (`rideFx.Wear` with the player as its owner, from her class's ultimate kind).
  - Midnight Ride is that broom climbing, flown by its caster's client (`Steer` and the root's climb, steered toward the
    camera's look by `WitchCore.Steer`), and empowers Potion Toss alone. A heal pops the potion's heart over the head
    (`witchFx.Heart`, a BillboardGui of squares).
  - Drawn by `Client/Utils/witchFx` and `potionFx`, `cauldronFx`, `rideFx`; models are `Models.Witch`
    (`Assets/models/Abilities/Witch`, its README).
- **The Gargoyle's** (numbers in `Shared/Core/GargoyleCore`): its statues are a leaf (`AbilityService/Statues`), drawn
  by `Client/Utils/statueFx` over `gargoyleFx`.
  - **Every Gargoyle flies on its worn wings**, drawn only (a stud over the floor, as the Lich glides): a winged `Glide`
    runs one clock for the body and the wings (`BodyPoseController/Wingbeat`, read by `EquipmentWearController/Wings`
    through `WingbeatOf`), switched on by `Passives/StoneHeart`'s client for every body whose Movement look is Wing
    Flight (the Gargoyle bundle's).
  - The wings never stop: the stroke comes forward round the body with the hand folded on its crease, as an upright
    bat's; each joint is on a curve of its own round the beat, the hand and each finger later than the one before, the
    two wings never quite in step and no beat the same as the last.
  - Each beat and change of motion is a `BodyPoseController.GlideCued` cue voiced with the statue's own wing sounds and
    drawn by `Client/Utils/wingsFx`. **A stroke's sound and dust are on its way down**: a cue for the sound, told by its
    attack before the DRAWN wings are fastest (Flap, a hard stroke's Surge), another for what is seen as the stroke ends
    (Gust, read off a stand-in on the arm's own spring: what is drawn lags the clock that drives it by an amount that
    changes), never one cue as the stroke is told to begin, and none while a cast holds the wings (Animations.md 46,
    VFX.md 78).
  - After changing the stroke: `PROBE=1 PROBE_EVERY=0.016 preview_flight.sh back`, then
    `Assets/effects/gargoyle/flight_cues.py` (each cue against the drawn arm) and
    `Assets/models/Equipment/blocky/wings_flight_check.py film` (every drawn pose against the body, arms, legs, floor).
- **The Mandrake's** (numbers in `Shared/Core/BogCore`; VFX.md 82):
  - Its pods are a leaf (`AbilityService/Pods`): each a ward of the field's, so monsters route round and bite it and a
    Witch heals it (`Structures`), spitting thorns dealt where they land, every thorn of a frame one Field.Damage an
    owner and damage, every spit one unreliable `PodsSpat`. Spitter Pod aimed at one of your own feeds it a level (a
    kind's `Price`, the Gold the server charges instead of the slot's own, on both sides).
  - **A pod spits only the way its stalk faces**: the server waits for its turn to a new body (`BogCore.TurnSeconds`)
    and every client turns it on the same timing.
  - **A pod is never destroyed while its level's pool has room**: parked and reused, as enemy rigs are; an overgrown
    look or the ultimate's giant is another parked rig (`Pod<level>Overgrown`, grown once), never a Size, map or glow
    write on a standing one.
  - Drawn by `Client/Utils/podFx` (pooled rigs a level, clips only on the nearest, the stalk's aim and the bulb's rise
    on the bones' rest frames: Animations.md 49); Big Bite by `biteFx` (roots dragging bodies through `Bodies.Drive`,
    the Giant Pod's head as the jaws), both over `bogFx`.
  - The ultimate is the Giant Pod, a model of its own (Animations.md 50): its buds fill balls of sap on the server's
    glob timing (every client works it out, so a ball is full as the word comes) and throw them; the mouth only spits.

#### DefenseService

The wards abilities stand (`TField.PlaceWard`: the Gargoyle's statues, the Mandrake's pods), held and placed on the nav
grid; a ward blocks its nodes and is the barricade field's target, bitten and blasted as a barricade. There are no
placed defenses of their own (no data kind: removed 2026-12-09).

#### The donors' gold guns

- Every gun has a `Gold` skin as its last (`TGunSkin.IsGold`), added by `DataCore` when the gun has a `<Icon>Gold` picture: no data
  file writes it, and the Fireball has none (all fire). It keeps the gun's own ModelName, so its kit, sounds, grips and heat are the
  gun's; `GunsCore.GetModel` alone draws it from `ReplicatedStorage.Models.GoldGuns.<ModelName>`.
- **Owned by what was given, never sold**: `TProfile.Loadout.HasGold`, written by `LeaderboardService.giveRewards` with the donation that
  reaches `DonationsCore.GOLD_ROBUX` (10,000 in all), and on load for a donor from before. `LoadoutCore.OwnsLook` answers for all.
  Locked, its slab on the weapons screen reads DONATE and opens the donate screen.
- Made by `Assets/models/GunSources/Gold` (README there): the maps from the live textures and meshes, the models in each place
  (`push.py`, **again after any gun's model or texture changes, and in the AFK place**), the icons (`icons.py`). A gun whose code
  animates its glow, and a piece `gunSpin` heats, keep their own glow map: gold there has no steady shine.

#### Painted guns (the STYLE PASS)

- A gun's own look is painted by colour slots, as a worn look is (Paint and ADJUST, below); a skin, the gold among them, keeps its
  colours. `GunSlots` (what each gun's slots are called and which parts wear its texture: a running game cannot read a
  `ColorMap`) and `paintMaps/Gun<ModelName>` are written by `Assets/models/GunSources/Gold/paint_maps.py`, **run after any upload of a
  gun's texture**. What no face uses is written as the nearest face's (`gold.gutters`): left in the old colour, it showed as a thin line
  along every edge of a repainted gun. A gap one texel wide between two faces is
  listed side by side in the map (`Seams`), and `paintPixels.Seams` draws each side in its own face's colour. The Fireball (all fire) and the Potion Flask (six textures) have none.
- Saved by gun Name as codes (`TProfile.Loadout.Paints`, `GunPaintCore`), asked by `Loadout.Paint`, told to everybody by
  `Loadout.Painted` only while `EquipmentService.CanStyle`: past a trial it stays in the save, undrawn.
- `GunPaintController` draws it on every gun in a hand, in first person, and on the copies a place hands it (`Track`: a back, the
  weapons screen's stage), the nearest ones only. A gun's code lights the appearance it had as it was taken in hand, so what is
  written there is copied to the painting (the Minigun's barrels still heat red).
- The weapons screen's COLORS (`WeaponsController/Paint`) is the locker's own colour rows (`Locker/Colors` with a `TSubject`) laid in the
  info panel where the gun's stats and upgrade stand: the name, the skins and the bottom slab stay, COLORS reads DONE, TRY and SHOW
  become RANDOM and RESET, and EXIT still leaves the screen. Without the pass a paint is a try-on that goes with the colours, and the
  bottom slab sells the pass. Icons (cards, slots, the match's weapon card) stay in the gun's own colours.

#### BoxesController (the box's screen, stage and stand)

The big box stands in the plaza's corner between SHOP and SHOOTING RANGE (`Stand`, drawn by each client); its prompt opens the screen, which cuts the camera to a small box of the player's own (`Stage`). A press fires `Boxes.Open`;
`Boxes.Opened` answers in the frame of the profile it changed, so the Gems, the snacks, what is owned and the bar are held as they were until the show reaches them (`Plan.PaidBack`: a Gem's share as that Gem lands). `Plan.Fill` works out every
time once and again when SKIP cuts it short; what is out keeps its time. `cosmeticBox/boxShow` moves the body and calls `Cue` for its sounds (`Sounds.Lobby.MonsterBox`).
**What everybody else sees of an opening is `Crowd`**: `Boxes.Shown` goes to the rest of the lobby with the prizes, and each client draws it: the big box spits out a little one (1, 2 or 3 by the graphics tier; past them the prizes come out of the big one), it is fed on the
same beats, and the best is held over its owner's head by its rarity. Nothing of it is drawn past 130 studs, nor while the watcher's own box is up. `Boxes.Announced` is the chat's line (`Crowd.Tell`). `BenchCrowd(places, snacks)` plays one with nothing opened.
AUTO SKIP is the shop's pass `BoxSkip`: held, it is on until turned off; SKIP without it asks Roblox's dialog while the show goes on. Neither it nor the shop's SNACKS is there for a player random items are restricted for, who is told where free snacks come from.

#### BoxesService (the cosmetic boxes)

`Lobby/Server/Services/BoxesService` opens up to ten of a box (`Data/Boxes`) in one `DatabaseService.Update`: drawn, given (`EquipmentService.GiveCosmetic`), paid for and counted before anything is shown, so leaving half way through the show loses nothing.
The rules are `BoxesCore`'s, on both sides: `Chances` is what the screen shows and what `Open` draws by, a promise's change included; `CostOf` says what a press takes (BOX SNACKS while any is held, as many boxes as they open; else Gems for the whole number; never both).
Saved: `TProfile.Boxes` (by box Name: openings, the bar's fill, the stars) and `.Snacks` (free and bought apart: `SnacksOf`). `Boxes.State` tells a client its counts, only while a box is out; every `Boxes.Open` is answered by `Boxes.Opened`, empty when refused, in the frame of the profile it changed.
A snack is a prize (`PrizesCore.Snacks`, paid by `prizes.Grant`): past 50 held a free one is 1,000 Gems, one paid for (`IsPaid`) is always kept. Off live: the switches `Boxes` and `Cosmetics`. **Everything that gives or sells a snack asks `BoxesCore.HasOut()`** where it could do so with no box to feed (the shop's section and AUTO SKIP, a mission's first prize, the AFK world's luck); the daily rewards, levels and spins hold
theirs in their tables. The chat hears of a new Epic in its lobby, of a Legendary or a Mythic in every one (`MessagingService`, topic `BoxPrizes`), once its show is over. The console's `box` opens one with no screen, kept from players or not. Check: `tools/lune/boxes.luau`.

#### EquipmentService (equipment, cosmetics, paint)

**EquipmentService** (global) + **EquipmentCore**: pieces kept for good (`Data/Equipment`, `TProfile.Equipment` by
Name; an `EarlyUnlock` piece is everybody's), one per slot. A match reads what the worn ones add (`StatOf`: max health
in CharacterService, armor on each blow, kill Gold in RoundService, damage in EnemiesService, ability haste in
AbilityService and, for the client's own count, `GlobalClient.Utils.wornEquipment`). **EquipmentDropsService** rolls a
boss's pieces for every player as it dies, their chances doubled by the DOUBLE LUCK pass
(`passLuckOf`), as are a completed mission's Bravo armor pieces. The first kill of a
boss always gives a piece, and no more than `EquipmentCore.SURE` kills go by without a new one (`TProfile.BossDry`; the
screen counts down by `SureIn`, off `Equipment.Sync`). **A set** (`TEquipment.Set`: the bosses' Tyrant and Brood) is one
boss's look and rarity, with no bonus (Balance.md 11). Console:
`gear give <piece|all>` / `gear clear` / `gear cosmetic <cosmetic|all>`.

**Looks** (PlanCosmetics.md). What is drawn is apart from what counts.

- Ten look slots by body place (`EquipmentCore.LOOK_SLOTS`: HEAD and EXTRAS three each, TORSO, LEGS, AURA, MOVEMENT),
  each drawing an owned look of its place (`TLook`: a piece's own look, the Accessory's in an Extra, or a **cosmetic**,
  `Data/Cosmetics`, `TCosmetic.Place`), saved by Name in `TEquipmentSave.Looks`. A slot never set draws the piece it
  follows (`EquipmentCore.FOLLOWS`), so a new player sees what they wear, and equipping a piece puts its look where the
  old piece's was drawn or into an empty slot. **A piece taken out, or replaced, takes its look off with it**, whatever
  slot draws it; COSMETICS can put it back on alone.
- **The first boss piece is taught** (2026-12-27): everybody who holds a boss's piece is walked through it by GOOBER once, whoever put it on by
  themselves from its look on. **He comes for them**: once the lobby is clear (results, receipts, any screen shut) `GearLeadController` has him
  point at CHARACTER, the one press that works then (`lobbyGuide.SetLeading`, `IsHeld`; never in the AFK world). Then `EquipmentController/Guide`, from
  whichever tab is up: EQUIPMENT, EQUIP, COSMETICS, the look taken off **or kept** (KEEP IT ON), and **his gift: GOOBER's Head**, put on there.
  - `EquipmentCore.GuideOf` says where they are (`EGuide`: Owed, Look, Prize), told in `Equipment.Sync`; `TEquipmentSave.Guide` is `Given` once the prize is, `Done`
    for good. The client tells `EGuideTold` (Taught gives the prize, only to who wears a boss's piece; Over; Skipped, which gives none). Left half way, he
    starts from there the next visit. A mission's or a bundle's piece is no part of it.
  - **SKIP TUTORIAL asks first** (`LessonSkipController`, the lab's lesson too): held for good, it says it never comes again and that the ? stays (`HowToGear`, three pictures).
  - Built from `Lobby/Client/Utils/gooberLesson` (`Goober` him, `Stage` the layers, `Timeline` what is to come, held while the skip is asked about, `Asks` the one lit button, `Plate` the ways out): **the next lesson takes them
    from there**. While he teaches, `CanTurn`, `Back`, `IsTeaching` (the classes' own presses) and the page's `pressed` actions hold every press, key and tab.
  - After a change: `tools/lune/gearguide.luau`; to see it again: `gear clear`, `gear give Spider Legs`. The visit log says when it was done or skipped.
- **GOOBER's Head is a head closed all round** (`Data/Cosmetics/GooberHead`, `TCosmetic.HeadLift`): the wearer's own head stays drawn, moved up into its screen and shrunk
  if it is a big one (`equipmentPieces.CoverAvatar`'s `lift`, `headFit.ShareOf`), and every other Head look is hidden while it is on (`EquipmentCore.SeenOf`). Its
  antennas are sprung (`EquipmentWearController/Antennas`). Nothing else gives it.
- **A class's own parts are cosmetics owned with the class** (`TCosmetic.Class`: the Minotaur's Horns and Bull Tail, the
  Lich Crown, the Witch Hat, the Spitter Shoulders, given by EquipmentService as a class is owned); **its movement is
  its bundle's** (Glide, Gargoyle Flight with the Stone Wings, Broom Ride, Stampede, Toad Ride (`Utils/toadRide`): PlanCosmetics.md section 8). Whether a look hides
  the avatar's own accessories is `TCosmetic.OverAccessories`; a class's own part hides none of them
  (`EquipmentCore.Covers`). What a class comes with (`TClass.Looks`, an aura too) goes into empty slots as it is picked
  and leaves as another is, while still on (`EquipmentCore.ChangeClass`).
- **How a body moves is its Movement look** (`EquipmentWearController.MovementOf`, read by the Doom, Horns and Stone Heart
  passives' clients and the Midnight Ride kind), and an ability borrows its part for the cast (a Gargoyle with no wings
  is lent them by `WingsCue`, a Witch riding no broom one for the ride; the Lich's crown cues need a crown worn).
- A whole look travels as one `EquipmentCore.TDress` (`PackDress`: a look Id a slot, then each look's paint and ADJUST),
  the locker's every change sent as `Equipment.Dress` and checked by `CanWear`; `Equipment.Looks` answers with what is
  owned, worn, painted and saved as outfits.
- **The Animal Box's looks** (`TCosmetic.Animal`, `GlobalClient/Utils/animalBox`; models `Models.AnimalBox`, templates `Effects.AnimalBox`, sounds `Sounds.Cosmetics.<look>`): each body read once a frame, each look's motion
  (`Motions/`) moving its own joints (`Rig`, a Motor6D a part). A blow, a coin and a boss are told to it (`Cue`, `SetBoss`). The Ghost Fox, the Turtle Surf, the Snake Body and the Mine Cart are movements: their motion lays the whole
  body out, handed to `BodyPoseController` as a seat (`AbilityController/Movements/AnimalRides`). A motion whose hands hold its ride (`Motion.LaysArms`: the cart's) gives its
  whole arms (`TSeatPose.Arms`, laid by `Aim.Lay`) in place of a hand's spot (`Aim.Grip`), and its trunk goes round with the ride while they are on it. How one is sent up again: `Assets/models/CosmeticBoxes/AnimalBox/README.md`, "In the game".
- **A ride is seen in first person, with its rider's legs and never the torso** (the user, 2026-12-30; `GlobalClient/Utils/ownRide`, which alone decides what shows: the ride's code, the worn pieces and the legs' pose ask it).
  The camera does not follow a ride's rise, so its own view damps it (`OWN`: a line a ride, `Steady`, `Move`, `Ducks`...; nobody else's screen changes): level, the crosshair is always clear. A new ride needs `Ride = "<Name>"` in its seat
  pose and a line in `OWN`, tuned with `Assets/effects/firstperson_rides/` (`film.sh`, `measure.sh`, `third.sh`). **A seat belongs to the ride that has it**: one that goes lets it be when `rideFx.IsRidden` or `animalBox.IsRidden` (Toad
  or Broom to Turtle left the body unseated, and unseen in first person: played in the Lobby through every change). **The PlayerModule hides the whole
  character again every frame in full first person** (`TransparencyController`), so what stays shown is put back by a render step right after its own (`keepLegs`, Camera + 2), never from a hook that may run before it: the legs were gone
  for a frame several times a second, and no offline film shows it. A pause keeps a ride (`animalBox.IsStopped`), and what is worn on limbs a ride stands in for goes with them (`showLimbs`: boots beside the snake).
- **ADJUST** moves a Head or Extra look (`EquipmentCore.ADJUSTS`, the weld's C0 past its attachment and its size;
  `equipmentPieces.Attach`), saved by look, with the STYLE PASS (Paint and ADJUST, below). Up to nine **outfits** (`TEquipmentSave.Outfits`, never the class): one slot
  free, the rest bought one at a time with one developer product (`EProducts.OutfitSlot`,
  `TEquipmentSave.OutfitSlots`, granted by EquipmentService after the dialog closes).
- **An aura is a cosmetic of its own slot** (`TCosmetic.Aura`: the Lich's through `doomFx`, a champion's through
  `championAura`, the Collector's toys through `GlobalClient/Utils/toyParade`, all put on by `EquipmentWearController`), `TCosmetic.Picture` its card's picture, as it has no model
  (the screen's avatar wears it in the dressing room, `EquipmentWearController.StageAura`; a story's viewport draws no
  particles). A cosmetic added to a bundle reaches those who got it before as they load (`ShopService`).
- **Nothing given is put on by itself** (the user, 2026-12-25: a #1 who played for hours never found where the crown came
  off), but a class's own looks as it is picked, and a gun. What is given is kept as new (`TEquipmentSave.New`, by Name) and
  told by `Equipment.Unseen`, before the Sync and Looks that hold it: CHARACTER, the tab (EQUIPMENT for a piece, COSMETICS
  for a cosmetic), the rail's section or the filter wear "!" and the card NEW, which stays until the screen shuts; a grid
  on show marks its new ones seen (`Equipment.Seen`). A receipt that gave something to wear (`TReceipt.Wears`) has EQUIP
  beside AWESOME! and a line that says where it is changed: `Equipment.PutOn` puts all of it on, a leaderboard's prize in the
  place of another's. Check: `tools/lune/newlooks.luau`.

**Paint and ADJUST (the STYLE PASS**, ShopCore's `"Colors"`, `ColorsCore.PASS`; COLORS until 2026-12-20, when it took
ADJUST too; Models.md section 63 has each model's slots and calls).

- **The pass's Roblox free trial paints for its session** (`ShopCore.TRIALS`, the only pass that may have one): the
  server hears it from Roblox (`UserOwnsGamePassAsync` yes, `GetPassOwnershipAsync`'s Owned no) as the player joins, as
  a prompt closes and on `Shop.CheckTrials` (the locker opening, Roblox's menu closing), keeps it in
  `GlobalServer/Utils/passTrials` and never saves it. **Paint and ADJUST are drawn for everybody only with the pass or
  its trial** (`EquipmentService.canStyle`): without either the save keeps them and the world draws the looks' own
  colours at rest, the locker still shows them under UNLOCK STYLE (`Locker/Bits.UnlockPass`, the foot of COLORS and of
  ADJUST), and a dress sending them back as saved is accepted (`EquipmentCore.CanWear`, `IsKeptPaint`, `IsKeptAdjust`,
  the locker's `Parts.AddsPaint` and `AddsAdjust`), so only new paint or a new move is a try-on and the rest of the
  locker still saves. ADJUST was free before 2026-12-20: what players moved then is kept and drawn at rest until they
  get the pass.

- `TCosmetic.Colors` or a piece's `TEquipment.Colors` names its colour slots, each painted its own colour, any colour or
  **a two-stop gradient** (`ColorsCore.TPaint`: Top, Bottom, Middle, Blend; saved as a code a slot,
  `ColorsCore.Encode`, 9 bytes on the wire), the gradient mixed in OKLab by each pixel's height over its slot's own
  height range. **Only a worn look keeps its paint**: a look taken off forgets it (`EquipmentCore.Wear` keeps the
  dress's paints alone, `ForgetUndrawn` after a piece's change and on load, the locker as it wears), so put on again
  it comes in its own colours and only a worn look's card is drawn painted, live (UI.md, "No live model"); a saved
  outfit keeps its own.
- **An aura has no texture: each of its slots is one colour family of its kit**, keyed on the family's own colour and
  moved by `fxPaint` (`GlobalClient/Utils/auraPaint`; a colour goes with the family whose hue is nearest; a gradient
  fades the family's particles over their life). A card whose picture is the aura's own colour shows a white copy
  tinted by the first slot (`TCosmetic.PaintPicture`, `Assets/ui/rendered/white_copy.py`: the Lich Aura; the champions'
  emblems stay as they are). **No two auras may differ only in colour** (a player repaints any of them): each has its
  own shapes, motion and beat (`championAura.BEATS`, VFX.md 77), and a new one is filmed beside the rest in one paint.
- A glow keeps its colour (its ramp in the generator's `PAINT_FIXED`) unless the generator says `PAINT_GLOWS` for the
  model (the Rex crystals, the Brood neon and fangs, the soul fire glow in the picked colour); paint_map.py fails on a
  glowing pixel in a slot otherwise.
- **A trick's effects follow its piece's painted glow** (`TEquipment.Glow`, `EquipmentWearController.GlowOf`): the trick
  calls its kit inside the kit's `Painted(color, run)`, which hands out separately pooled copies recoloured by `fxPaint`
  (`ColorsCore.Shift`: only the kit's own colour family moves), so a boss's own effects are never painted; anything a
  kit runs on after a call (rides, waves, delayed beats) keeps the paint it started with. A cosmetic's glow does the
  same through `TCosmetic.Glow` (`EquipmentCore.GlowOf`: the Lich Crown's fire, the Stone Wings' motes). A glow written
  by code (a trick's, the crown's breath, the wings' pulse) looks the handle's appearance up at each write, so a repaint
  carries it on.
- Every client repaints the texture itself (`GlobalClient/Utils/lookPaint`, a SurfaceAppearance on an EditableImage:
  Roblox builds one from nothing else) from the model's paint map (`Utils/paintMaps/<Model>`, every pixel a tone of one
  slot's ramp, written by `Assets/models/Equipment/paint_map.py` from the uploaded texture: run it after every upload of
  a paintable model's texture), so its own colours are exact and a colour is a whole ramp worked out in OKLab
  (`ColorsCore.Ramp`). A new paintable model names its slots in its generator (`PAINT`: a ramp a slot, keyed on the tone
  the slot reads as, never its commonest) with no tone shared between slots.
- A runtime SurfaceAppearance takes only EditableImage content for every map (an asset id or a read-only DataModel copy
  is refused), so a glowing model's emissive mask is loaded once as an editable image (`paint_map.py` records its id)
  and every painting of it shares it; it stays a SurfaceAppearance, the only thing that glows.
- A painting for a body in the world is built by six Actors (`paintWorker`, each writing its band into the image), 2 ms of
  each frame however many wait, one finished a frame, and what the handle wears stays on
  until it is ready; a picture's (a handle outside Workspace) is built at once (`lookPaint.Paint`; the pixel loops are
  `paintPixels`, native).
- `EquipmentWearController`'s paint pass paints only the nearest looks (16 x the graphics scale, the local player's
  first) at 4x within 40 studs and 2x past it, the rest in their own colours (an editable image is 1024 px a side at most,
  so a texture over 256 is drawn at the most that fits, `lookPaint`'s `fitScale`); an outfit card's picture is painted at 1x
  (`lookPaint.THUMB_SCALE`). Needs "Allow Mesh / Image APIs" on in the experience's settings; filmed offline by
  `tools/ree/lookpaint.sh`.

**Drawing worn pieces.** Every client draws everybody's looks (`EquipmentWearController`: accessories in
`Models.Equipment`, a Folder a model, each Handle a MeshPart welded by the attachment it names, which R6 bodies carry;
a piece can be several, one a limb; their model file draws them Pixelated).

- A mesh with a `Pivot` moves on the body (`EquipmentWearController/Joints`: the Rex Legs' tail bones and the Rex
  Skull's jaw, springs the body's motion and the tricks drive, Animations.md 29; its `Brood`: the Spider Legs' six
  two-piece legs, the abdomen and the fangs, each Pivot in its joint's own frame, Animations.md 30; its `Phylactery` and
  `Trophies`: the floating lantern, its lid, skull, fire and chain, and the belt's six skulls, Animations.md 32; its
  `MiniGoober`: the Starter Pack's butler, his float, glances and the act of a throw, Animations.md 72).
- **A screen on a piece wears a face at a time** (`TPiece.Faces`, `equipmentPieces.ShowFace`): an accessory's `Faces` folder
  holds a SurfaceAppearance a face, and showing one parents it to the handle. So whatever hides, fades or copies worn
  parts covers it, as a SurfaceGui would not be. `lookPaint` never paints it, and it is no part of the piece's glow
  (`SurfacesOf`).
- **The Mini GOOBER's trick** (`Service` on both sides, `TricksCore.TRICKS.Service`): the server chooses as the kills fill
  (hurt, crowded, neither) and tells everybody what and, for a bomb, where from the wearer's root; it counts THROW and
  the thing's FLIGHT later, as each client draws it landing. His rig tells the trick each beat it is seen making
  (`TShow`), and a throw nobody saw him make still leaves. The field answers `HealthOf`, `Crowd` and `Pay`
  (`tricksArena`, `RangeTricksService`). `tools/lune/goober.luau` runs its rules.
- **The bosses' other versions' pieces** (`EquipmentCore.VersionDropsOf`: a `Drop.Enemy` that is a version, TEnemy.VersionOf): sure on
  that version's first kill, apart from the boss's promise, and given on load to whoever beat it before. The Crystal Heart's trick is `CrystalPull`
  and the Egg Sac's `Hatch`, both sides (`tools/lune/versiontricks.luau` runs their rules; VFX.md, their section). A hatchling is no enemy: the
  server keeps a place, a body and two clocks, and tells a word each time it changes (`Tricks.Fired`, whose last value is the body it is about:
  the network has one free event left, so a new thing joins an event it fits); a place says where it draws a body
  (`EquipmentTricksController.SetBodyFinder`).
- **Dragon's Hoard** (the Dragon bundle's, trick `Hoard` on both sides): `TTrick.Paid` tells a trick that a kill paid its wearer Gold and whether it was a
  jackpot (`RoundService.OnKillPaid` -> `tricksArena` -> `EquipmentTricksService.Paid`; the range counts every kill as paid), so `Killed` is the others' as it was.
  `TField.Jolt` shoves and hops one body (nothing on the range). The rig (`EquipmentWearController/DragonHoard`) flies by its own wing beats and counts them and its
  lid's slams, which the trick voices. `tools/lune/hoard.luau` runs its rules.
- **A piece that floats off the body rides the root, never the Torso**, and trails it round an arc (where the body is
  and which way it faces on two springs, its lag eased, never clamped): 3 studs out, every clip and lean of the Torso
  and a hard clamp on a run shook it (measured: the second difference of its world position read at the last render
  step). It carries ADJUST's move (`TPiece.Adjust`).
- A tell for "about to fire" never runs on a state shown out of play (a jar drawn full in the lobby trembled all the
  time).

**The lobby's screens for it**: the classes screen's EQUIPMENT tab (pieces, WEARING) and COSMETICS tab, **the locker**
(`EquipmentController/Locker`, PlanCosmetics.md section 4: a rail by body place (ItemCard's wide cards, the mark
beside the word), one panel with the place's slots, ITEMS | COLORS | ADJUST, a foot slab, OUTFITS, UNDO | REDO |
RANDOM | RESET | FRONT under the avatar, which stays turned as the hand leaves it there until FRONT), over one stage.

- Every change in the locker is worn on the avatar at once and sent whole; a paint past a look's own colours or a move
  off its rest without the pass is tried on, never sent, and the foot sells the pass.
- The stage and the classes page each dress a bare copy of the avatar through `Lobby/Client/Utils/classAvatar` (a
  class's size, then `PutOn` a dress, `Move` its movement), so a change on one page shows on the other: a stage never
  copies the live body's worn pieces, which a screen opened before the change kept. Another class shown on CLASSES
  wears the look with what it comes with put on.
- **The copy stands in the dressing room** (`Lobby/Client/Utils/dressingRoom`, Maps.md section 12): while the classes
  screen is up the camera is taken behind a cut into a room only that client has, far from the plaza, and the page on
  show stands its copy on the pedestal (`avatarTurntable.BuildInRoom`); the player's body stays where it stood. On
  COSMETICS the camera eases over so the avatar stands between the rail and the panel (`dressingRoom.SetCenter`). What
  hides its rider or is wider than the page's room is looked at from further off and a little from its side
  (`classAvatar`'s `VIEWS`, `dressingRoom.SetView`): that diagonal is its front, where it comes back to when let go. The
  room is lit in the shown thing's rarity; the avatar drops in as it comes up and hops on in a puff when another class
  replaces it or a whole look changes (UNDO, RANDOM, an outfit). A place without the room (a story) draws the copy in a
  ViewportFrame.
- Every tab stands one rig, the equipment page's copy of the class worn, kept for the whole visit
  (`EquipmentController.StageCopy`), so a tab change moves nothing; only another class shown on CLASSES, or a body whose
  mount CLASSES takes off (`Classes/Stage`'s `RIDE_SHOWN_AS`: the Dragon Ride hides its rider, so the page shows the Dragon
  Flight; the user, 2026-12-31), gets a copy of its own, stepping on in a puff (`dressingRoom.Stand`), the one off the disc waiting on it hidden (`hiddenBodies`).

#### The tutorial's intro (StationController, TutorialService; 2026-12-17, round 5: the fall and the landing, `tutorial on`)

The room the intro's shots 3 to 5 play in (PlanTutorial.md section 2, Maps.md section 19), on one client, far over the map.
The offline films (`Assets/cinematics/intro`) run these same files, copied with their `PlayerScripts` requires pointed at the
films' mounts (`mounts.sh`), so a change here is filmed as it is.

- **`Room`**: dresses a copy of `ReplicatedStorage.Models.Station` (`tools/tutorial/station.luau`) and plays its moments:
  `Mode` (a trooper's line, and their hatch, name, lamp and stretch of cornice with it), `Blow` (the fist: `Punch`), `Alarm`
  (swept down the room from the desk at `SWEEP` studs a second, each beacon coming on as it gets there), `Run` (the way to the
  last pod lit), `Hatch`, `Pass` (a meteor by the far window), `Quake`. Every light is a piece with its own colour on its way
  (`tint` with a wait or a speed from the desk), written only while it moves. It writes `Lighting.Ambient` itself: the lobby's
  almost full ambient while calm, falling with each line lost.
- **`Punch`**: VFX.md 30 and 68 on a metal top: a white first frame, a square ring, bars of light along the top, voxel sparks
  and arcs, dust rolled flat, glints, smoke out of the dent; the top cut and sunk (`Dent`), a hot twin of it cooling, cracks
  running out and cooling; bits of the desk thrown that bounce on it and on the floor; the broken edge light spitting for
  three seconds. `Smash` is the headset spiked into the desk: the same layers, fewer, from a copy of the holder placed where
  it lands (an emitter moved and fired in one frame draws once). No cracks: the user did not want lines out of the dent.
- **`Screens`**: the vitals, the squads, the dig (Fossil Dig from above, `Assets/ui/station/digmap`: the four's pixels
  pinging on their beats and going out with their lines, the dead closing on them, the T-Rex before them; written only
  as a piece changes), the signs, the header, the desk's small screens.
- **`Space`**: the lobby's sky pieces (`Models.SkyPieces`) hung for the room's windows (the giant behind the last pod, the
  moon in the left side window, three belts of rocks) or for a scene out in space (`Hang`, `ShowRocks`).
- **`Look`**: the place lit as the station on this client and put back after (the lobby's sky, bloom 1 at 24 over 2, no
  sun, air or grade). LightingStyle cannot be set at run time: the Game place's Soft stays. `Impact` is a blow's grey
  first frames. The room writes `Ambient`; `OutdoorAmbient` keeps `Room.SKY_KEPT` of the calm light, and `Space` lifts the
  worlds' glow as the room darkens: with both following the room the planet in the windows went dim with the alarm
  (sent back), pinned the room's red went grey through its windows.
- **`Shots`**: where the scene is seen from, the films' and the game's one set of numbers. `Fly`: `station look`'s camera.
- **`Scene`**: the whole scene on one clock (`Scene.T`), from the roar cut dead to the pod through its hatch: the losses,
  the fist, the headset torn off and spiked into the desk, GOOBER readying the pod unasked (its line, then `Room.Run`), the
  walk, the pod, the name card, the launch (`dropPodLaunch`,
  the lobby's, moved to GlobalClient Utils for it). It returns the camera; whoever plays it gives a stage (`TStage`: the
  room, the pod, the body, the headset, and hooks for the cues, the lines, the card, the flash, the black, the grade). The
  films' `Shots/Vitals` is that stage in ree; the game's is `init`'s `begin`.
- **`Commander`**: any R6 model posed with no Animator (the player's avatar copied in the game, the films' stand-in). Poses
  on springs (the station's own `POSES`), the stride from the reference walk's legs (Animations.md 56, `REF_*`, its studs a
  cycle worked out from them so the planted foot keeps its place), `Reach` (the right hand put on a point, turned as the
  poses turn an arm, so a hand-over never swings the arm the long way round its length: that was a 65 degree snap),
  `Clip` (Clips), `Anchor` (the root held on a seat while a walk carries the body to it), the walk's `STYLES`, `HandNow` / `HeadNow` (this frame's hand and head from the Transforms written, not the parts, which a
  joint reaches a frame late).
- **`Headset`**: `Models.StationHeadset` (`Assets/models/Station/CommanderHeadset.rbxm`, uploaded) as a rig placed whole
  each frame; `Break` throws a piece off on its own (the aerial, on the spike). From the grip the headset is placed at the
  hand times the offset taken that frame, so it never leaves the hand.
- **`Clips`**: clips sampled at any moment: `Models.StationClips` (GetIn, Launch and the commander's seat,
  `PoseCommand`, from `Assets/animations/Pod/pod_clips.py`; never uploaded: sampled, not played), each packed into a
  StringValue by `put_station.py clips` (as KeyframeSequences they were 9,959 instances in every match). The films'
  own are still sequences: it reads both.
- **`Overlay`** (vide): the letterbox, a radio line typed under its speaker's tag, the name card, the flash, the black;
  stepped by the scene's clock. A scene that hands back to the player lets it go with `Overlay.Leave` (its bars slide
  away and its black lifts on UiClock, then it destroys itself), never `Destroy`: the bars cut off read as a snap. **`Cues`**: `Sounds.Station` (the films' cues rendered one file each by
  `Assets/sounds/Station/render.py` and uploaded), flat; a bed (`Looped`) runs until the scene stops it, `Cut/All` cuts
  everything. `warmAssets.Place("Station")` fetches them as `station` is typed.
- **Another scene taking the camera closes it** (`LOST_SECONDS` with no frame asked for): left open, the match stayed lit as
  the station (found in the first playtest, the run's own pod arrival). It will not open while another scene has the camera.
- **`Fall`** (shot 5 after the hatch, on from `Scene.LENGTH`): out in space the pod falls at **`Planet`** (the lobby's,
  `Models.Planet`, under the station, +Y toward it) while **`Rain`** brings the meteor event's violet rocks down on it from
  every side (`Impacts`, copied from the films' spread by `Assets/models/Station/spread/spread.py`) and the crystals' light
  runs out from each: `Models.PlanetSpread`, a shell a step, each holding every step before it, so one is shown at a time
  and nothing stacks. The lobby's launch the scene left the hatch on (`dropPodLaunch`, handed on by the stage's
  `Launch`) burns on down the fall in space, its jet, ribbon and tail, the hull heating as the lobby's pods do
  (`Scene.Heat`). Then on fire over the map, the lens riding beside it so the fire it sheds streams up the frame (from
  above and behind, the pod hid it), GOOBER's one line over it, every pod's burn (`dropPodShow.Burn`: the blaze, the
  meteor's fire on it, the shock rings), speed lines and clouds; the look inside was cut (the user, 2026-12-20). Its
  lights stay all up and blue from the moment they came on in scene 4 (`Colors.Ready`, the arrival's). The second pod stood apart at `Fall.CABIN` is made here for the landing's dark pod.
  Its stage (`Fall.TDrop`) is the landing's too.
- **`Landing`** (shot 6): the run's own pod (`dropPodShow`: its fall on fire, legs, brake, crater, settle, doors) lands
  where the server said, seen from the eyes the arrival's are worked out from (`podViews`, which the server checks clear
  before it picks the spot); a bigger blast over it (`meteorFx.Land` at `BLAST`), the impact frame, the title (`Overlay.
  Title`), the crowd walking in, the hull drummed on in the dark (the cabin again, `Look.Shot("Dark")`, kept until the
  cut to the door: hidden a frame early, the commander sat in the open sky), the door, the game's `GetOut` with the
  commander's gun drawn from their hands on its last two steps (the copy `Adopt`ed then and handed `Riders.DrawGun`, as
  a pod's rider), and the camera turned round the short way onto the player's own view and field of view (`podViews.Turn` to
  `CameraController.ReturnPose`), on which it hands back: eased from rest to rest, never past it (the user's pick, 2026-12-27). The pod shuts and lifts off behind them (`init`'s `leave`).
- **Bravo's faces** (`GlobalClient/Utils/bravoFace`, 2026-12-20, in both places since the bots' recruits took three more faces, 5 to 7; Assets/models/Bravo/faces, round 3): **one face a trooper
  for their head and their portrait, as GOOBER's is**. The face is the head's front, a 20 x 20 grid at 16 pixels a stud
  (the helmet leaves about 14 x 11 in sight), and the portrait (32 x 24) is the helmeted head at that same pixel with
  those very pixels for its face. `Data` is written by `face.py` (never by hand), `Draw` draws it (`lune run
  tools/lune/bravo_face.luau` checks it against `face.py` pixel for pixel, after `parity.py`), `Clock` is its life (a
  pure function of the mood, the line and the time: blinks, glances inside the eye, a mood change blinking through with
  a hop, the mouth at GOOBER's voice pace, a cut voice's static). Both are drawn into EditableImages at 8 texels a pixel
  and sampled smoothly (by `ColorMapContent` on a Decal of a clear shell over the head: the engine draws no EditableImage on a Humanoid's own
  Head; every head of a trooper shares one), at UiClock's time,
  so the mouth on the head moves with the line on the radio; a client refused an EditableImage shows the uploaded
  stills (`upload_stills.py`). Who sets the moods: `Dig`'s `FACES` beats and each line's own (`DialogueController.Bravo`
  from `Dig`'s and `Scene`'s `Radio`), the crystal field (held still in a fright), the tutorial's
  ALIVE plates (`extractedPanel`: relieved, then each one's glad look as the stamp lands). A scene showing heads calls
  `bravoFace.Step()` every frame (it writes a picture only when its face changed).
- **`Dig`** (2026-12-20, the films' `Shots/Fall` and `Shots/Bravo` ported onto the map the run is played on; on from the
  load, before `Scene`, only in the tutorial, `SetDig` from `TutorialController` giving it Bravo's places): the station
  and its sky out of the world and the tutorial's dusk up (`Look.Off`); Bravo (`Client/Utils/bravoSquad`: a blocky R6 body
  each in the squad's uploaded kit, `Models.Equipment`'s Bravo Helmet, Vest, Boots and Pack, holding the SCAR, the
  Machine Gun, the Sniper and the Pump Shotgun built by `buildGunTool`, mapped to the Game place's ReplicatedStorage as
  the lobby's is, and held by `BodyPoseController`'s own hold once they fight) **standing easy at their posts, on the floor, knowing
  nothing** (the user's, 2026-12-20). **Who each of the four is, and the one tell each has in every scene, is `Bravo.md`'s:
  read it before touching any of them** (the user's, 2026-12-21). **Bravo stand before the dig's front** (`TutorialService/Field`'s
  `BRAVO_FROM_HEAP` along `BRAVO_FRONT`, the Fossil Dig's west: the pit straight ahead, the heap in its middle, as in
  the mockup; the user's, 2026-12-20). Until the hit each is at a thing of their own
  (`StationController/AtEase`: the posts and every beat; `Commander`'s poses, all breathing over them,
  `Commander.Breathe`): Reyes on the radio with his back to the pit, an arm out to each as he looks at them; Kane's
  machine gun swung up in one fist (its weld let go and the gun placed from the hand each frame, `holdFromHand`,
  `placeRifle`'s `tip`); Mira's rifle turned in her hands (`roll`), never a look at the sky; Doc talking at Kane.
  **From the hit to the hand's cut they are never still** (the user's, 2026-12-20; `StationController/Shaken`, its beats
  on their own clocks): the blast skids each off their post (never sprung back: the post moves to where it leaves them),
  each taking it on their own tell, every sole on the sand (`MiraChase`, `DocCover`, `ReyesLow`, `KaneWall`: their legs
  solved for the feet), Kane walked over to before Doc (`goBeforeDoc`), all ducking as the floor's wave passes under
  them, the lens holding on them two seconds after the hit (`Dig.T.CUT_PIT`). Mira's rifle is flung out of her hands
  ahead of her (`dropRifle`, `stepDropped`): after it, low, on her stride, down on a knee and reaching it
  (`Commander.Reach` on its grip), and it turns into her hand about the grip as she comes up with it (`takeRifle`).
  Under the hand's cut she checks it, looks up at the crystal, steps back from its pulse and from the hand, the rifle up
  at it (`stepMiraHand`). In the ring each is found on their tell (`Tune.RING`), then out of it into the hold's stance
  just before the hand-over (`READY`). In the fight and through the roar what a body does over the game's hold is
  `StationController/LastStand`'s, through `BodyPoseController.Stance` and `.Act` (the left arm off the gun, the head
  turned). Filmed offline, the game's own Dig: `Assets/cinematics/bravo_dig/dig.sh`. The meteor is the shower's own (`meteorPieces.GrowRock`: its plates opening on
  their beat and its heart glowing as in any shower, at 3.2 times its size, its carrier's fire grown with it) in the
  T-Rex's green (`TakeRock`'s `Venom` colourway: Meteor and MeteorCrystal have a `green` folder, painted by their
  generators, that no shower picks), with the green shard standing out of its breaks, steep enough to come over the canyon's wall, **the lens following it** (a
  spring on the look, `aim`, never ahead of it, in close while it is far) down into the pit beside the heap; the impact
  frame, the pit's rock thrown up, a wave tearing the floor out from it and the field's crystals bursting up as it
  passes, each with its own sparkle, chips and torn floor (`OnDigBeat` "Grow" -> `TutorialController/Field.Grow`: the
  field is buried as it is laid, `Field.Bury`), each heard from where it stands, one voice at a time on a take and a
  pitch of its own (`Field`'s `hear`). The green shard flies out of the crater (a curve whose last stretch runs along its own length into
  the bone, end over end slowing to come in point first, a green streak behind it) into **the top of his skull** (the
  rig's Head bone on the Rebuild clip's first frame, `HEAD_IN_HEAP`: the heap's parts take no rays), drives in and
  springs back and rocks on its point, beats twice (light running down it into the bone, `RebuildPulse`), sinks in
  from the second, and his stones wake green round a heartbeat (`fossilHeap.Wake`, a scene's level in place of the
  boss's way) as his eyes take his glare (`trexFx.Glare`). **The crystals raise the dead** (the user's, 2026-12-20): the
  field's crystal nearest past Mira beats quicker, goes white and lets go in a pulse (`OnDigBeat` "Raise" ->
  `Field.Raise`: the mission's giant crystal's fuse run down, then its breath, a ring and its tick; `whiten`, a white
  Neon copy of each prism faded in and out), and **each body is woken by a shard out of its crystal and climbs out only
  as the shard lands** (the user's, 2026-12-20: the game's own Magic shard diving into the sand, never a ball of light):
  the server picks the spot and its crystal (`TutorialService`'s `raiseDig`, `shardDig`), tells the client
  (`Cutscenes.TutorialShard`: the crystal's foot, the spot, the flight's seconds) as the shard leaves, and spawns the
  body when it lands (`stepShards`), so its rise waits for its shard; the client flashes the crystal white and flies
  it (`Field.Shard` -> `Client/Utils/raiseShard`: `shardPieces`' Magic model and trails, spinning on its long axis,
  arcing over and diving tip first, its pop, the house sand kicked up, `mummyFx.Rise`, and a ring; `SiegeSoul` as it
  leaves, `MoundHit` as it goes in). The first hand comes out by a crystal of its own, seen past Mira
  (`TutorialCore.DigPlaces`, `DigHand`; laid by `TutorialService/Field`'s `digStone` before the strewn ones, always 23.4 studs from her: the nearest
  of the strewn ones was 23 to 73 off, as the landing's place moves every draw after it); then every crystal round them does, and the dead climb out, **the server's own crowd**, by
  the crystals that woke them and **on every side** (`EBeats.DigHand`, `DigRise`: each on the next bearing round
  Bravo, the golden angle on, by that side's crystal or on its open floor, their shards leaving over
  `DIG_SHARD_SPREAD`, thickest at first; shown as arriving to every client, `EnemiesService.ShowArrivalToEveryone`,
  so each plays its climb wherever the camera was), closing on Bravo. **The four are the same bodies throughout**: under the cut to the overhead each stands on guard in
  the ring (`formRing`) and is handed to the game's hold in their own time once the crystals let go (`handOver`,
  `HAND_OVER`: `BodyPoseController.DrawFromHands` carries the gun up from where Commander left the arms), then fights in
  a stance of their own, heaving (`BodyPoseController.Stance`, `STANCES`), swinging onto the dead on a spring; `TutorialService` drops the nearest within `DIG_REACH` every `DIG_EVERY` as
  their guns fire on what this client draws; the quake, the T-Rex (a copy of the boss's rig on its own clips:
  `Rebuild`, `DiveSink`, `DiveRise`, `Summon`; **the mesh's front is its +Z**, so its pivot is turned to look where he
  does) **pulling himself together out of his heap on his Rebuild** (its first frame is the heap's pose, so the swap
  shows nothing; the boss intro's own beats and shots, `REBUILD`, `REBUILD_SHOTS`; `DigRex` throws down the dead round
  the pit), cut before its roar into his dive (the boss's: the floor heaving ahead of him), **his crack racing at them
  under the sand**, bending round onto them from the way he faced (the boss's glowing steps and shouldered floor;
  `TutorialCore.DigCrack` on both sides: `DigCharge`, the server throwing down the dead over it as it passes, and the
  field keeping its crystals off it), seen low beside them down the open floor, up out of the floor before them (the four
  thrown back from him and every gun turned on him: `jolt`, a shove and a lean on springs about their feet, as the quake
  and his landing jolt them too) and his one roar over the four from their side, **on his Summon's own Roar marker**
  (`T.ROAR_CLIP`, `T.ROAR`: the clip from just after his rise lands, its jaws open 0.85 s in, slowed from there,
  `ROAR_SPEED`, so it is still roaring at full at the hard cut as his voice is; the four lean back from it, heads up at
  him, and hold fire as it hits), the hard cut (`DigOver`: the crowd cleared, the body parked, Bravo's own four
  crystals grown under the cut). Its sounds are the game's own, layered flat; Bravo's lines are typed, unvoiced.
- **`init`** plays `Dig`, `Scene`, `Fall` and `Landing` on one clock (`LENGTH` after the dig's), hides the player's own body (`hiddenBodies`)
  while the copy plays and gives it back once `BodyPoseController.TakenOver`. `Look.Shot` gives each shot its light
  (space, inside, dark; the Environment scales off inside, or the place's sky lights the cabin). `station play <seconds>`
  holds the clock still there (`holdAt`), and `StationController.Hold(seconds, isStopped)` holds the intro or stops any
  scene from a probe. **With no Studio window to capture** (a headless Studio draws its UI only),
  `tools/tutorial/shot.py <out> <name>` pulls what the client has in its Workspace and renders it offline from the
  client's own camera in about a second (the crowd as blocks, a boss as a block of its size; again with an eye, a look
  and a field of view to try another camera on the same moment): every scene camera here was judged on those frames.
  **A scene camera is never cast from past its look point** (that came back off the floor's own plates and put the lens
  inside the commander). The Cannon's ground shots are laid out by `pickView`: on a shot's first frame its eye is turned
  about the commander, mirrored and brought in (`VIEW_YAWS`, `VIEW_REACHES`) until the lines from what it looks at to
  the lens's middle and corners are clear of the map (invisible walls seen through, the crowd and the commander
  excluded); a frame still blocked near the lens is brought in along that line (`keepSeen`, `PULL_MOST`).
- **What a scene is staged with is there before its cut**, a few pieces a frame (`AHEAD` in StationController: the station back in the
  world over the dig's last 3 s, the drop's rain and cabin over the hatch's; `Escape`'s cabin and photo under the lift-off;
  `Utils/parentInTurns` for a set already built). In one frame on the cut each held a phone 60 to 140 ms. A cut that comes sooner
  (a skip) makes what is left at once, and the close finishes it before it is thrown away.
- **TutorialService** (server): `tutorial on` sets `IsOn` and restarts the run (`MatchService.Restart`, every system of
  the run cleared and every body fresh); `MatchService`'s arrival then calls `TutorialService.Begin` in place of the pods':
  each body held hidden in Bravo's ring for the dig, then parked off the map (`PARK`), unhurtable, and told where its pod lands (`Cutscenes.TutorialIntro`, the landing
  from `PodService.LandingFor`). The client says its beats (`Cutscenes.TutorialBeat`, in order, once each): 1 the pod is
  coming (the body sat in its seat where it lands, the dead raised round it and shown to everybody), 2 it hits (the run
  begins, **a kill pays only once it has**, with its first wave held; every raised body within `BLAST` killed, paid to
  the rider; more raised further off), 3 the door is open (the body stood at its ramp's foot and let go, the wave let
  go). A client is waited for while it says its intro plays (`EBeats.Playing`), moved on after
  `INTRO_QUIET` without a word (or `INTRO_MOST` in all), and drops what is left of its intro if it comes back
  (`CutIntro`); one cut short says 3. `tutorial off` restarts the
  run as an ordinary one and gives back what it made unhurtable.
- **The story after the landing** (2026-12-18, PlanTutorial.md section 3), no waves: `TutorialService` drives it on the
  game clock, a phase at a time (`Out`, `Wave`, `Upgrade`, `More`, `Stretch`, `Shoot`, `Stand`, `Rex`, `RexUp`, `Charge`,
  `Cannon`, `Down`, `Shard`, `OnePod`, `Escape`), each ended by a timer if the player never ends it, and tells its client
  each step (`Cutscenes.TutorialStep`, `TutorialCore.ESteps`). The run is **scripted** (`RoundService.IsScripted`): it
  pays its kills, but no wave starts, no boss's way fills, no chest or weapon pad comes by itself, and **no upgrade pod
  or event comes at all** (the user's, 2026-12-19: `UpgradesService` never owes one, `EventsService` refuses to start
  one). **It keeps nothing** (the user's, 2026-12-20): its kills pay run Gold alone, and `Server/Utils/unsavedRun`, on
  with `TutorialService.SetOn`, keeps every saved reward off (`AddGameplayGems` pays 0; no XP, records, difficulty
  opened, shards, boss pieces, orders, feats, boss kills or leaderboard kills; `saveRun` writes nothing): a new
  system that saves what a run earned asks it too. **All but its kills in the index** (the user's, 2026-12-26), so a new player has
  prizes to claim as they reach the lobby: the Game place's `IndexService` holds them until `Tutorial.Step` says it is over (seen
  through or walked out of) and drops them if they leave half way, since a save with an index is no new player's (`hasPlayed`). The class
  is the Human whatever the save says (`AbilityService.RunClass`), and nobody wears anything until the next run
  (`EquipmentService.SetBare`: no equipment, not even the headset, torn off in the opening; no cosmetic, aura or
  movement, nor their stats). A blow leaves the commander 1 health at the least
  (a `CharacterService` guard). Its beats: the Decoy thrown out of the dark pod's door for them on its press
  (`AbilityService.CastFor`, the landing held until it: `Landing.IsWaiting`, `tutorialPrompt`), far out
  and to one side (`TutorialCore.DECOY_AT`), standing `DECOY_LIFE` whatever bites it (`AbilityService.Keep`, a kind's
  optional `Keep`) so the commander is out and has their body back while the crowd is on it, unhurtable until it is set
  off as its life ends (`AbilityService.Detonate`) with every monster on the dig dying in its pop (`ESteps.Cleared`);
  the first wave follows the pop (`OUT`); the commander lands armed (the user's, 2026-12-20: the ladder's first gun in
  hand since the run began, nothing disarms them; the landing's copy draws a copy of it on the walk out,
  `Riders.DrawGun`), the Foam Cannon's slot opened with a wave of `TutorialCore.WAVE` (6, `ESteps.Wave`), counted on the
  goal (`Cutscenes.TutorialCount`, the rest killed for them at `WAVE_MOST`); the Double Barrel, the one buy taught, from
  the weapon card coming in then (`ESteps.Upgrade`: its Gold made up if short, `offerNext`, `WeaponService.Upgrade` for
  them at `BUY_MOST`) and a wave of `TutorialCore.MORE` (16, `ESteps.More`). Each wave pours out of the crystals
  nearest the commander as the stand's dead do, smaller (`WAVE_POUR`: one crystal for the first, two for the second;
  `planWave`, through the stand's `stepPours` and `pickPour`, `ESteps.Pour` and `shardDig`, a body counted into its wave
  as its shard lands), and its last `TutorialCore.LAST_MARKED` are outlined as a round's last few are
  (`EnemiesController.MarkLast`, the round's own outline on the near rigs' Highlights, shown to the commander wherever
  they are) with no ENEMIES LEFT words: the rounds count none of the tutorial's bodies. Up to the T-Rex nothing comes
  but out of a crystal. **The scan comes under the second wave** (the user's, 2026-12-21: after it,
  the commander stood 18 s with nothing to do), told inside its step at its fourth kill or `SCAN_MOST` in (`stepScan`),
  with no goal and no scene: a ray from the sky lands `TutorialCore.SCAN_LANDS` after,
  on open floor `SCAN_OUT` ahead of where the commander's body faces and clear of every crystal
  (`scanSpot`, sent as the step's place), and its shockwave throws the dead round it (`EventsService/Shockwave`);
  GOOBER's word on Bravo follows (`onScan`; they stay still: Reyes's knock is gone, 2026-12-22). The wave down, **the commander shoots a crystal**
  (`ESteps.Shoot`; which one is the client's to ask for, from what its player sees: `TutorialController/Pick`, pointed at
  by `Shoot` with its beat, its mark and `podGuide`'s arrows from their feet, VFX.md 114; any counts): the client counts
  the blows it draws landing (`onWall`; a swing, a lob or the foam by the crosshair, `stepHands`), each with a word in its
  damage's place (`DamageNumbersController.ShowWord`), tells the server the crystal of each (`EBeats.Struck`) and
  `EBeats.Answered` at the third (`TutorialCore.STRIKES`; unshot, `SHOOT_MOST` ends it from `pickTarget`'s, never within
  `SHOOT_GRACE` of a shot), whose anger runs out over
  the field (`Field.Anger`) as the stand starts on that crystal (`startStand`, `TStory.Struck`);
  the minigun at its top level for the stand (`WeaponService.GiveForRun`), which
  lasts `TutorialCore.STAND` (the goal counts it down: `Screens.Goal`'s `Note`), the meter filled at its end. Its dead
  pour out of the crystals nearest the commander, wherever they stand (`planStand`, `pickPour`, `stepPours`: `POUR.Total`
  over the stand, a crystal after another every `POUR.Every` on the golden angle round them so they come from every
  side, each shining `TutorialCore.POUR_CHARGE` (`ESteps.Pour`: `Field.Raise`, its burst) before its share climbs out
  beside it over 1.3 to 2.6 s, each body under a shard it throws into the sand (`shardDig`, `Cutscenes.TutorialShard`), the last pours the biggest), raised through `EnemiesService` as a run's spawns are and
  hunting as a run's crowd does, at `POUR.Health` times their health so the minigun takes a short burst a body (a Basic
  three of its bullets, a Heavy thirteen) and a third to a half of the crowd is still on the commander at its end. Over its last seconds the T-Rex's steps are heard nearing (the client's `stepRex`),
  and the heap stays gone for the whole story (`fossilHeap.Hold`): he walks in on his Intro (`BossIntroService.Arrive`'s
  `isWalkIn`, on a stage whose floor nothing walls), unhurtable, then sent under the floor to burst out of it right before the commander, facing them,
  where their camera looks (`AOIService.GetCameraLook`), `AWAY` off where he dove and clear of every crystal (`TutorialService/RexSpot`;
  `BossService.DiveTo`, his own dive, asked where he comes up until he breaks the floor (`aimRex`): his forced charge ran wide or stopped at the pit's edge 40 studs off);
  the slow motion `SLOW_AFTER` into that burst, the dead round the commander and in his way down as it starts (`clearGround`: the
  scene's cameras stand on that ground), the world at
  `SLOW_SCALE` and the monsters' own clock at a crawl (`TimeService.SetEnemyCrawl`); from the press their clock is
  put back (`CRAWL_CALLED`) so he is up and over them as the beam lands (his snout over them: the films' T-Rex is 1.8
  times this one's size, so the same frame needs him that much nearer); the Cannon's call (the
  client's `EBeats.Cannon`, sent as the thumb comes down on the button in its scene, so the real cast's call and mark are
  heard there and never on the player's press; `CANNON_MOST` casts for a client that never says) lets time come back as
  its scene's salute ends (`TimeService.EndSlowMotion`, `TutorialCore.CANNON_SECONDS`, from the thumb), and he falls as
  the beam lands, his feet kept as `RexFell` (the client lays his remains there: `TutorialController/Remains`, the
  fossil heap moved where he fell, `fossilHeap.Lay`, his lying body taken in the same frame, `EnemiesController.TakeCorpse`; since 2026-12-24 he is
  the WRECK from the beam on: `TutorialController/Wreck` has the wreck's rig ready from his charge, and on the Cannon's `Land` beat, its flash all white,
  puts it in his pose on his spot, hides him (`EnemiesController.Hide`, never `TakeBody`: the boss's own death effects are kept), throws his pieces and starts his Death almost still until the server's
  kill; `fossilHeap.Lay` shows `TRexStory.WreckFallen` inside the heap's Model, the heap itself unseen under it, and `Settle` changes it for `WreckHeap`, the Rebuild's first frame, before scene 13; with any of those models missing he falls and lies whole); the shard flown out
  of him to the commander's hand over `SHARD_FLIGHT` (`StationController.ShardMoment`, nothing to pick up), one pod
  (the beam's blast kills every body left as he falls, `rexDown`; a few stir out of far crystals, `STIR`, through the
  stand's own pour path; it lands `ONE_POD_WAIT` after GOOBER says so, its place following them (`aimPod`,
  `TutorialService/PodSpot` on the real floor, `ESteps.PodAim` to the client's `dropPodShow.Steer`)
  until `ONE_POD_LOCK` before it lands (`PodLock`), before it is in sight: never steered where it is seen; its dome goes up as it lands, the upgrade pod's own: `domeFx` on the client, `domes` and
  `UpgradesService/Pod`'s `RaiseDome` on the server, held by `TutorialController` until the escape takes it over;
  from the lock the commander goes to it with no prompt: `StationController.Board`, `Boarding`'s run: the Cannon's scene's own copy (`THeld`,
  the live body hidden and held still, safe and gunless since the shard was taken), or with that scene lost the body driven
  through `AbilityController/Steer` as an ability drives it, a copy of them taking over a few strides out, that frame
  the `Extract` beat and the escape's start; its cameras planned over the ground by `StationController/Eyes`;
  `tools/tutorial/pod_sweep.py` tries it all from every floor of the dig), and the escape held as a cutscene that leaves the match running
  (`CutsceneService.Play`'s `isLiveScene`: under a held match the crowd froze and the pod's fire stood still): its door
  shut, the dead claw at the dome, and its lift-off bursts it (`Pod.BurstDome`, the `Lift` beat). It starts on an empty map (`EnemiesService.ClearAll` in `Begin`), and **every pod
  standing on the map walls its floor** (`navFoot`, held in `mapRoom`) as it comes to rest, crushing whoever it came
  down on: the crowd walks round the landing's and the one pod's shells, never in through them; no body is raised on
  walled floor. The dig is at dusk on the client while the story runs (`TutorialController/Dusk`, the mockup's light,
  laid before the intro's station looks and put back after any scene's). The scan's ray is `TutorialController/Ray`
  (the Orbital Cannon's mark and slam, smaller and violet, built in code: filmed by
  `Assets/effects/tutorialscan/preview.sh ray`), and its wave out of the landing `TutorialController/Scan` (VFX.md 107)
  with `Field.Scan` lighting each crystal as the front reaches it. The landing's Decoy is pressed as in any run (the user's, 2026-12-20: the same code): the scene's
  gate (`AbilityController.Gate`) lets its first press of slot 1 through to `AbilityController.Cast`, so the card punches
  and cools, the throw kicks and is heard (flat: its body is hidden), and the server casts it, paid (the landing's
  hit made up its Gold and kept its doll: `AbilityService.Keep`, `TutorialCore.DECOY_LIFE` and `DECOY_REACH`, every one
  of the dead round the pod), from the doorway (`SetThrowFrom`) to `TutorialCore.DECOY_AT` (`SetAimAt`), dancing
  Gangnam then 67 into its pop (`SetDances`, `decoyFx`); the door's beat throws it for them only if no press came
  through. It pops a little after the hand back (`setOff`). The
  intro opens on the dig as the loading screen lifts: the server says the run is the tutorial as soon as it knows
  (`Tutorial.Coming`, from `SetOn`), and the screen is held for what scene 1 opens on alone (`OPENING_GROUPS`: `warmAssets`' `Dig` with
  the meteor in it, squad Bravo's paint, their hands and the T-Rex's heap), 8 s at most and never for the UI's images. **The scene itself waits for
  what is still missing** (`DIG_WAITS`, 2026-12-26): its clock eases to a stop on the evening, before the meteor, until the heap, the meteor and the
  crystals can be drawn, and on his lit eyes, before the first of the dead, until they and the T-Rex can, 12 s at most each, then it goes on without.
  `warmAssets.IsDrawn` is what says so: fetched, its paint too, and drawn (what the screen waits for stands before the lens under it). The heap is
  hidden in every run but this one, so `fossilHeap.Hold` puts it back as the run is known to be the tutorial's (kept gone, the shard fell into nothing); from the run being ready it shows PRESS ANY KEY TO SKIP, which
  goes straight in (`LoadingGate.CanSkipHold`). **Everything after them comes behind the intro, a scene at a time**
  (`warmAssets.InOrder`, `StationController`'s `FETCH_ORDER`: the deck, the drop, the landing, the class and the gun, the match's own,
  the Cannon and the photo): all at once they shared the line, and two of three new players sat 21 and 23 s on this screen
  (2026-12-26). Holding to skip the intro moves the landing to the front (`warmAssets.SkipTo`). A new scene's things go in the set of
  the scene that shows them; `tools/lune/fetchorder.luau` plays the order. (Bravo's: `bravoSquad.IsDrawn`, their images fetched as
  pictures, then drawn once, as a SurfaceAppearance comes in only once drawn). The
  station's studs, the sky in its windows and the map on its screen do too, four pieces for 3 s each (`StationController/Ghosts`, and again under the escape for the photo's windows): nothing else on the dig wears them, and the cut to the room is a hard one. The
  planet, a minute away, streams in unseen under the dig (`Planet.WarmUnder`, three shells at a time); waited for in the
  black it was 4 s of it on every join (2026-12-22: 4.0 s -> 0.2 s, in Studio). Only an intro opening in space (`station
  play`, `tutorial scene` 3 to 5) still waits in the black for it, 8 s at most. It gives up its
  camera only after 3 s with no frame, counted in looks while the client runs (`watchLost`: on the clock, a phone back
  from the background lost its intro), stepped at most 0.25 s a frame. Its end pays nothing (its results show no Gems), marks `Tutorial.Step`, turns
  the tutorial off and sends the squad home (`TutorialService.OnFinished`, MatchService).
- **The story told by its waves** (`TutorialCore.COUNTS_WAVES`, PlanTutorial.md 3a; Studio and the test places, off live until the user has seen it, and with it off nothing below runs).
  The count is `Utils/storyRun` (`SetWave`: up only, 0 for none, its own `Now` on `UiClock`), drawn by the HUD's own plate (`HudController/Wave`, `Story`). `HudLive` is a kept root
  (`UiFade.SetKept`), so the plate comes in over the landing, under the letterbox's bar, and stands over the Cannon's prompt; whatever else is in that root and must not show through a kept
  scene hides itself (`Views`). Waves 1 to 3 are the phases `Wave`, `More` and `Third` (`WAVE_SIZES`; the scan and the funnel's second wave go with the last, `LAST_WAVE`); the stand's are its pours:
  `planCount` starts a crystal a wave on `TutorialCore.StandWaves`, `hurryCount` brings the next up to 0.4 s sooner by the kills, and `ESteps.Pour`'s second vector carries the wave its burst starts
  (the network has no id left for an event). The boss's is the client's own, 1.5 s before he comes. `Dusk.Deepen` moves the dusk's light toward violet a wave at a time, only with no scene up:
  a scene's light puts back what it found, so it is put back on scene 13's cut (`Escape`'s `Dig` beat). `TutorialController/Unrest` is the ground giving way: planned from the field's own crystals,
  round the pod's dome, clear of Bravo, of the T-Rex's remains and of the commander's way, one length and three bricks a frame. Its bricks are `coreBlocks` (the map's own floor in loose
  cells, `Warm`ed while the pod is called, stepped by it alone: no giant is ever up here), its light soft Beams laid flat under them, a sheet standing in the air and at most 6 lamps; a stretch
  with no bricks is only cracked (`SHUT`), as light with none beside it is a line. A cut of the lens puts down what stands before it (`clearView`). About 37 lengths, 156 beams and 70 bricks on
  High, 120 beams and 60 bricks on Medium, 47 bricks and no lamp on Low; nothing is written between breaths. Out by `Clear`. Filmed by `Assets/cinematics/boarding/film.sh` (`DIG=1`).
- **`TutorialService/Field`** lays the crystal field from one seed: the meteor shower's own crystal (Models.md 78) at
  sizes of its own, Bravo's four back to back between the pit and the landing, Reyes's the nearest the pit (the
  commander holds in front of them facing the heap, so the T-Rex's charge comes at them over open ground: 2026-12-20),
  Bravo's own four walled only once they stand (`WallBravo`, at the dig's cut), the rest clear of the landing, of the
  ground the walk out is filmed from (`FRONT`), of Bravo and of the T-Rex's way, then more by the floor farthest from
  any (`fillFar`: a player in a far corner was 140 studs from one, and a wave took 23 s to reach them), never on a stair
  or across a way through; each walls its floor (`navFoot`) and holds it (`mapRoom`). `Cutscenes.TutorialField` sends it.
- **`TutorialController`** (client) draws the story: the field (`Field`: `meteorPieces` clusters under `Workspace.Arena`,
  struck through `WeaponController.OnWall` and never broken, a collider each; Bravo's four with a trooper half out of each
  from the scan's ring reaching it on (`bravoSquad`, kept far under the floor until then; `bravoShut` seats them, each caught on their
  own tell from `Bravo.md`), the crystal solid and lit from within. The four crystals stand apart, none through another, each turned and with only the prisms that fit
  (`TutorialCore.BravoCrystals`; `BravoCaught`, where its trooper comes out of it, `BravoStood`, where they stood before; `meteorPieces.Trim`; the server lays the rest of the field round
  `BRAVO_SPOTS`, where the fight has them, so the four can move and the field does not). One pulse of four Highlights shows their shapes through everything the first time the player's own view has
  them, then is destroyed: `stepPulse`, never in a scene, the user's, 2026-12-24), GOOBER's lines
  (`DialogueController.Goober`, its face and a mood each, bare and lifted over the HUD out of a scene: `Begin(bar,
  isBare)`), the goal (`Screens.Goal`),
  the Cannon's prompt (`Utils/tutorialPrompt`, the ladder's), the green shard (`Utils/greenShard`: the T-Rex's own
  shard model, `Models.Shards.TRex`, Models.md 123), the one pod and its countdown, the results (`Screens.Results`). **Each HUD button is
  taught in its own place** (the user's, 2026-12-18, Ballarc's way): every button is hidden through the story
  (`GlobalClient/Utils/hudLocks`, read by the abilities and upgrades columns, the item strip and CHARGE NOW) and opened
  as it is taught (the Decoy in the dark pod, the Foam Cannon with the first wave, the weapon card at the Double Barrel, the ULT
  card at the T-Rex's charge, never before: the user's, 2026-12-19); the Health card and every paid button stay hidden.
  The Decoy is taught on the HUD's own card: its ScreenGui stays up through the scene's hide (`UiFade.SetKept`,
  `GroupKept`), so the press and its cooldown are seen on it (the user's, 2026-12-20). A card comes in on the hotbar slot's spring, and the weapon card stands
  in the Health card's place while that one is hidden, sliding down to its own as it comes in (`Upgrades`' `Lift`). The
  buy waits for the HUD to be back (no scene up, the cutscene fade over) before the card opens and is lit. A lesson lights the real button (`Utils/tutorialPrompt` over
  `GlobalClient/UI/Spotlight`: the screen dimmed round it, a ring, the action's own key (`KeybindsController.Key`, live) and what it does beside it, squares from GOOBER's face,
  irising out softly once taken), always the HUD's own: in a scene with the HUD down, the abilities column's roots
  (`HudAbilities`, `HudUltimate`) are kept up through it (`UiFade.SetKept`) while the prompt is, never a copy drawn for
  it. **The world crawls under a prompt** (the user's, 2026-12-21): its client says it is up every
  `PROMPT_TOLD_EVERY` (`EBeats.PromptUp`), each word a lease of `PROMPT_LEASE` on `TimeService.SlowMotion`
  (`TutorialService`'s `slowUnder`), let go by the press (`endSlow`), so a client gone or stuck never leaves it slow; what
  waits on the player there counts `RealFor` (real seconds with the match running), never the game clock. The Cannon's
  slow motion is the server's own (`charge`). The ultimate's press is
  the story's until its moment (`AbilityController.Gate`). The HUD's wave pieces stay away (`Utils/storyRun`).
- **The commander's moments** (`StationController.Moment`, `Moments`): the player's body hidden and held under a copy
  (`Commander.Copy`) that plays the Cannon's scene; the scan is no moment (a ray in play, 2026-12-20). The one pod is GOOBER's line over a field the beam cleared (2026-12-20). The caller and the
  satellite are `ReplicatedStorage.Models.OrbitalCaller` and `Models.Satellite` (Models.md 103): rigid parts, a bone
  turned about its part's `Joint`; both fetched as the field is laid (`warmAssets.Place("Tutorial")`: drawn only when
  wanted, the satellite came in late).
- **`Cannon`** (2026-12-19, the ending film's `Shots/Cannon` ported shot for shot): the moment from the T-Rex's charge.
  The world greyed and blued with the slow motion (its own ColorCorrectionEffect, the film's numbers), a look at him
  coming, the commander with the caller in both hands (`Commander.Device`: the film's hold, the left arm mirrored from
  the right's `armTo`) and the camera coming round onto him; the prompt on its `Prompt` beat, and **the scene holds
  until the press** (`StationController.PressMoment`, from `AbilityController.Gate`, or for them at the ladder's end:
  `pressCannon`). Then the hands over the left shoulder, the thumb lifted and down on the button, whose `Press` beat
  sends `EBeats.Cannon` (`castCannon`: the server casts then); space: `Satellite` (the model posed as the film's: rails open, ring and lens run down the barrel and
  turn, wings, dish, the shot's kick, the glow up its rails a level at a time) and Doomsday's gather and ray in red
  (`GlobalClient/Utils/cannonRayFx` and `cannonRayKit`, written by `tools/tutorial/cannon_rays.py` from `doomRayFx`
  and `lichFx`: run it again after changing either; the RayFx kit is `Effects.LichFx` recoloured on the client, its
  seals, runes and rings swapped for the house square frame: no magic circle on the Cannon, the user's, 2026-12-20);
  back behind the commander, the hand off the brow, and the land when the game clock reaches the real cast's beam (its
  `TargetSeconds` after the thumb), with the film's impact frame; the scene follows the live T-Rex, and after the land
  looks down onto the shard his armor throws out (`StationController.ShardMoment`); its sounds are the film's mix laid from the game's
  own (`CUES`). **`Escape`**
  (`StationController.Escape`): in, the door, the lift-off, the climb, the window and the squad's old photo (`StationController/Photo`: a set staged far out of sight, played to
  its flash; the print in the hand is `UI/SquadPrint`'s card, seen from the commander's own eyes: its picture taken
  ahead without the commander, and the player's own body, posed as the flash catches them, drawn over it in a
  ViewportFrame on the same lens: Animations.md 69), the dig (the knock, the heap's eye),
  black, the results. The landing's walk out is filmed low from well out in front of the door, and the field keeps that
  ground clear (`TutorialService/Field`'s `FRONT`). The landing's crowd is heard by its own climbs and groans: the
  `Intro/Swarm` cue (22 groans layered by script) is no longer played.
- Not built: the first join's teleport. The avatar is copied from the character, so worn pieces drawn outside it
  (`wornLooks`) are not on the commander (a light it carries, a class aura, is).

#### A new player's way in (LobbyTutorialService, 2026-12-21; the teleport redone 2026-12-25, into the tutorial in Studio)

A profile with no run played (`GlobalServer/Utils/hasPlayed`) and `Tutorial.Step` 0 is sent from the lobby straight to
the tutorial's run, before it has seen the lobby: its client is told the step `Sent` and holds its loading screen
(`LoadingGate.IsHeld`, no skip), and once that client has said it is ready the server reserves a Game server of theirs alone and
teleports them with a token saying `IsTutorial` (`TJoinData`), which `MatchService` reads before anything of the run is set
up (`TutorialService.SetOn`: the Human, nothing kept). The join's own loading screen is the teleport's cover
(`TeleportCoverController`: a second cover closed in over the same title). There, `PodController.EndHold` lets the
arrival's black go as the intro takes the screen; left to run out, it hid the intro's first 12 s and then put the HUD up
over it (only `tutorial on`, a restart, had ever played it).

**Nobody is sent on from the lobby before their client says it can be** (`LobbyTutorialService.WaitReadyAsync`: its
loading screen is drawn, `ESeen.Ready`, any pre-roll ad is over, and 2 s more; a friend's match invite waits on it too, its
screen held over the lobby by `Hold`).
`Player.Presence` is not enough: it says Connected as the place is in, just before our own start holds the client for
seconds, and a client teleported there can freeze for good. A player sat 15 minutes on the bare first cover (2026-12-25;
the likely cause, not proven). One that never says so is never sent.

The teleport is `TeleportAsync` onto a `ReservedServerId` made for the trip, the same at every try. **A teleport may
neither start nor fail** (2026-12-25: a new player sent on three joins and never in it, the second try refused as "already
in progress"), and the call itself may not come back: 30 s with no answer lets them into the lobby (`TutorialMissed`:
`NoAnswer`), and only one Roblox says has failed is tried again. A late one may still take them.
`lune run tools/lune/lobbytutorial.luau "$PWD"` plays each of these. **Studio plays a teleport now, by `TeleportAsync`
alone**: the playtest goes on in the other place (`tutorial run` there; it resets the Revolver and the Decoy of the Studio
save). The pads, PLAY AGAIN and a friend's invite (`LobbyService`, `MatchService`) still use `TeleportToPrivateServer`,
which Roblox no longer supports: to be moved once this one has run live.

Never a player kept from playing: three tries a join, three times in it in all (`Tutorial.Arrivals`, counted by the
Game place, so a teleport that never gets there costs nothing), the `Tutorial` switch, Fossil Dig switched off, or RETURN TO LOBBY in it (`TutorialService.Decline`:
on to the lobby's gifts, never sent back) leave them in an ordinary lobby. A friend's match invite wins: they go to it,
and a match that takes nobody sends them to the tutorial after all (`LobbyService`'s `sendToMatch`). The onboarding
funnel is told every step on the way (Analytics.md). `tutorial run` in the lobby plays all of it as a new player does.

- **Left half way, it starts at the landing the next time** (2026-12-21; played in Studio): the pod's hit writes
  `Tutorial.HasLanded`, and `TutorialService.Begin` with no scene asked for starts such a save at scene 6, as `tutorial
  scene 6` does (one 208 ms frame on a PC). `tutorial on` is always scene 1; `tutorial run` forgets the landing.
- **A run played without it owes them the gifts** (2026-12-21; run headless): `LobbyTutorialService`'s `oweGifts` takes
  `Tutorial.Step` 0 to `RUN_DONE` for whoever `hasPlayed`, as their profile opens in the lobby.

#### The tutorial's lobby part (LobbyTutorialService, LobbyTutorialController; 2026-12-21, played in a Lobby playtest)

PlanTutorial.md section 5: the first gun, the first ability level, then an ordinary lobby.

- **The run's results come first**: `MatchService`'s `saveTutorial` writes `LastMatch` as the story ends (never for one left half
  way), marked by `TMatchRecord.TutorialGold`, and `ResultsService` shows it as any run's. That mark picks the results'
  three cards (`LobbyEnteringController/Stats`) and hides the Xp header; it sets no record, and the Starter Pack's clock
  passes over it (`ShopService.startStarterClock`). `open` waits for the screen to go and points at its button (`Arrow.Beside`).
- **They lead somewhere** (2026-12-29: 24 of 190 new players left on them, half after 11 s, with LOBBY alone to say what came next):
  while the gun is still to be had (`LobbyEnteringController.LeadTo`, told by `TutorialStep`) the three stats stand in the first
  rows, the gun slams down on a burst card under them (`LobbyEnteringController/Gift`, `UI/BurstCard`: FREE WEAPON, its name) and
  the button says GET IT. 0.9 s after the gun has struck the
  lobby goes all but black round the button for 1.7 s (`lightGift`, `UI/Spotlight` with its `dark`: GET YOUR FREE WEAPON, the
  arrow by it, TAP on a touch screen), then opens and the arrow stays (the user, 2026-12-29: so no player can miss it); presses
  go through the dark, and SHARE's choice lets it go. Left alone they go by themselves after 8 s, the button filling with light
  over the last 3, the gun and the photo each seen for 4.5 s first; never once the photo was gone for. The gun comes down only when its pictures are in (`HeldPictures`, held
  from the step's word, which a real return gets under the loading screen: ready 2.5 to 3 s in on the A13, the screen up at 6 to 8;
  the console's `tutorial on` starts them as the results open, so there it can come 6 s late).
- **The squad's photo on those results** (`LobbyEnteringController/Photo`, over `UI/PhotoOffer`, the print and its button for any results
  screen): `UI/SquadPrint`'s front drawn flat, the player in it from their own body in the lobby (`Utils/squadFigure`; the avatar
  the results load took 9 s on the A13, and is only the fallback). It is there with the first cards (0.6 s), so there is time to share
  it (the user, 2026-12-29): the record comes under the loading screen, and `prepare` asks for all of it then. SHARE (SAVE where `PolicyService` does not allow sharing) works as
  often as it is pressed and opens `UI/PhotoPicker`, a ScreenGui of its own over the tutorial's arrow: OLD PHOTO, the print
  with its paper out to the edges, or FULL PICTURE, the moment whole (`SquadPrint.Spread`: one scene in three uploaded
  pieces, `Assets/cinematics/photo/scene_upload.py`, tinted for the old one). Roblox shares screenshots alone, so either is
  the screen's shape and never transparent. The pick is captured by `Utils/printShot`: a flash that uncovers the picture
  over the whole screen hides the camera's trip (`Stage.Look`) to a sheet that fills the lens 1,500 studs up, for as long
  as the capture takes (near 2 s on the A13); Roblox's capture (`Utils/photoShare`) leaves every ScreenGui out. Each look's
  capture is kept while the results are up.
- **The step is worked out from the profile, never kept** (`LobbyTutorialCore.StepOf`, Lobby/Shared): `Tutorial.Step` is 1 once
  the run is done (the Game place's TutorialService) and 2 once this is; between them, the gun not owned, then the ability
  on level 1, then nothing. A gift switched off live is passed over. `LobbyTutorialService` tells the client as it changes
  (`Lobby.TutorialStep`); `Finish` writes the 2 as a party's pods drop.
- **The server's step goes to None as it gives the last gift**, ahead of its Gems landing: the client plays on through the
  landing, the cheer and the hand over (`isEnding`), and lets go by itself.
- **The gifts go through the real purchase**: `Loadout.Buy` and `Classes.Upgrade` ask `LobbyTutorialCore` for the price (nothing, on its
  own step, once), so the screens' own flights and landings play. `lune run tools/lune/levels.luau` checks they are given
  once and nothing else is.
- **`Client/Utils/lobbyGuide`** is what it holds of the lobby: the one press allowed (`Guard`, on LobbyController's and
  WeaponsController's actions), the HUD's pieces shown so far (`OpenedAt`, read in `Hud`'s `awayOf`), the gift and who pays.
  LobbyController reads it as `Hud.Guide` (its main chunk has no local left), and `LobbyController.IsCovered()` counts it, so whatever
  waits for a clear lobby waits for it.
- **The controller is phases** (`ENTER`, `CHECKS`), stepped only while the server has the player on a step: each ends on what the
  lobby shows, never on a timer, its beats run in the order they are due, and a press nothing came of lights its button again. A button found nowhere for 8 s lets the player go, with a warn.
- **The hand over** (`Free`): PLAY slams in, `lobbyGuide.End` brings the rest of the HUD in and frees the body, and GOOBER's line
  stays up over it with an arrow over PLAY (`Arrow`) (`IsTalking`, which the daily rewards wait for).
- Its lines are `UI/Radio` (moved out of the Game place's DialogueController, which draws the match's) with `UI/Radio/speak`'s voices.
- Console: `tutorial on` / `off` in the Lobby; `on` shows a made-up tutorial's results first.

#### The drop pods (PodService, PodController; 2026-12-14, played in Studio by probe, not yet seen by the user)

The aircraft left the runs (its code is kept beside its model, `Assets/models/Heli/game_src/`). PlanTutorial.md 4b is
the design; Models.md 100 the model; Animations.md 57 the clips.

- **`PodCore`** (shared): a pod's frame stands on the floor under its middle, its door toward -Z. `SEAT` is where a
  body's root is held, `FOOT` where it stands at the ramp's foot, `ArcFrame` the arrival's arc, `LightsLit` the timer.
- **`podViews`** (shared, `Shared/Utils`): where the arrival is seen from, worked out from where its pods stand: the
  front shot's eyes (each the nearest that holds everybody, whatever the count) and the turn round a player onto their
  own view. Shared, because the server tests the very way the client flies; a narrower screen widens its field of view
  (`FovOn`) instead of moving the eyes.
- **`PodService`**: `Arrive` (lays the arc out on the map's old helipad when it has one, else where the squad stands.
  `PodService/Spots.Arc` takes the first place with **room for the pods and for the camera**: eight turns there, then
  every 8 studs out to 120; each floor level, clear and joined to the squad's, the sky over each pod clear, nothing at
  or between the front shot's eyes and the squad, nor in any player's turn. With none it lands on the nearest to it and
  warns. Each body is stood at its ramp's foot; `Cutscenes.Arrival` carries each pod's place and turn), `OpenRest` (a pod on a ring 12 to 20 studs from each
  standing player, door toward them: `Rest.Pods`), `Board` / `Unboard` / `SendBack` (RestService's handlers: the root
  is anchored in the seat, freed `GET_OUT_DELAY` plus the clip after it asks to leave), `Extract` (the lift-off's
  scene, then `OnExtractionDone`).
- **After `OnExtractionDone`** (MatchService): whoever went home waits under the EXTRACTED panel's PLAY AGAIN and LOBBY
  for `PodCore.EXTRACTED_SECONDS`. The whole squad: the run is held as under the wipe's results (State Ended with
  `isHomeward`: the same votes, countdown and LOBBY, no revive or doubling) and every vote starts it over in place. A
  lot going home while the rest fights on votes apart (`homewardLots`, the results' `ReturnTimer` and
  `PlayAgainVotes` fired to it alone) and goes to a fresh run of the same map, difficulty and mission on a reserved
  server of its own (`launchRun`: a token through `JoinData`, as a lobby pad's). Out of time, voters go on to a fresh
  run and the rest to the lobby (UI.md, "The trip home").
- **After a giant the whole rest waits for his death's clip** (`TEnemyBoss.DeathLength`, on the game clock; `RestService.stepFall`): pods, stall, chests, PAUSE
  and the timer open whole at its end, and on the client `RestController.IsFalling` keeps NEXT BOSS, SKIP WAVE and the missions' arrows away. The Core's own
  ending is longer than his clip, so nothing waits twice. Every other boss's rest opens as it did.
- **`RestService`**: `Rest.Choose` is now made at the pod. Extract needs the body at its door; None gets it out again;
  Continue sends the pod back and cannot be taken back. With everybody chosen the timer is cut to
  `RestCore.CHOSEN_SECONDS` (a choice taken back puts it where it was). A player with no pod (down as it opened) is
  not waited for. The panel's cards are read, never pressed.
- **`PodController`**: the arrival and the lift-off are scenes on their own clocks (`Timeline`, `Shots` on
  `cameraPath`). **The arrival is one move from the front** (2026-12-16): down with the pods, the squad walking out, the
  pods leaving behind it, then from `HAND_BACK` a turn round each player's outer side onto their own view. Until then
  it cut to a shot from behind the squad at offsets made for one count: it stood against a pod's back wall with two and
  three players and inside one with four. A scene's shot is placed from its pods, never from numbers of its own, and
  filmed for every count (`Assets/effects/podarrival/film.sh`). A rest's pods stand in the world with this player's own prompts (`PodCore.PROMPT_*`, drawn by
  `PromptController`), two edge marks (the EXTRACT card's green chest over its door, the KEEP GOING card's pink flag
  over its lever, each folding into its own prompt as that comes up), the way to it on the floor (`Utils/podGuide`,
  VFX.md 100), the ring of lights as `RestController.SecondsShown`, and the seat's view
  (`CameraController.Seat` round the window, `WeaponController.SetMounted`). The rest's choices are said where they are
  made: the tip beside the EXTRACT (door) or SEND IT BACK (lever, KEEP GOING) prompt (`RestController.ChoiceTip`,
  `Utils/nearTip`): what it pays and how many of the squad chose it. No cards stand over the world; the host's PAUSE
  stays under the wave plate (`RestController/Panel`). A rest's pod never lands on floor something holds: with no
  room passing every check it takes the nearest floor nobody holds before it would ever stand beside its player.
- **`WalkIn`: into a rest's pod on their own legs** (2026-12-27; until then the server put the root on the seat, 10 to 12
  studs in one frame, and the copy began at the ramp's foot facing in: "the player snaps inside the pod and then does the
  animation"). From EXTRACT the real body walks one curve from where it stands, at the speed it has, to `PodCore.RAMP`,
  turned in at 8 radians a second at most, steered by its own client (the emotes' `Own`, over `Steer`), its movement look
  eased off it and its gun let down (`BodyPoseController.Hold(model, true, true)`). The copy waits on GetIn at
  `GET_IN_FROM` (its first stride, 5.3 studs a second) and takes over from the body's drawn place, pose and speed
  (`Riders.Mirror`, `TakeOver`: inertialBlend on the copy's own joints), a longer blend for one whose way was blocked. A
  teammate's walks as its own client walks it and is taken over the same way. **The server only holds the root where it
  is**, at the ramp (`PodCore.IsAtRamp`, no sooner than `WALK_LEAST`, no later than `WALK_MOST`), and moves it to the seat
  once the clip has sat, unseen. GET OUT is up from the first step: on the way it only stops them there, past the ramp the
  body sits first and gets up in the same blend, the door never shut. Out again, the body is held in the copy's pose until
  it takes its place and leaves that pose blended (`Riders.Return`). The view leaves from where it is, at rest
  (`SEAT_GLIDE`). **After any change to it run `tools/ree/podwalk.sh`** (a player's own screen and a teammate's, twelve starts).
- **`Riders`**: a copy of the body with its root in the seat and an Animator playing `podClips`. **The real body is hidden
  again every frame** (`Riders.KeepHidden`): the PlayerModule's `TransparencyController` writes a hidden body's parts back, and one hidden
  once was left sitting over the hole its pod had drilled (podwalk.sh checks it). **A clip that does
  not loop is kept on its own clock** (`ClipAt`): an animation that arrives late is caught up, never played from its
  start behind its beat (the first take walked out half a second late), and is held on its last pose. **The real
  body is held (`BodyPoseController.Hold`) while its copy stands in**, so a glide, the Stampede or a mount's seat eases
  back in after the hand back instead of appearing whole, and **a pod scene lets bodies' poses run through the match's
  hold** (`BodyPoseController.RunThroughHold`): the arrival hands each body back 3 s before it lets the match go, and
  frozen there the gun stayed low and pointing down from its draw. A rest's copy hands back only once its body is out of
  the seat (this client's own placed at the ramp's foot, another's let go by the server), never shown in it. **The
  copy is a live stand-in, so nothing jumps at the hand back** (2026-12-17, measured by probe: torso 0.05 studs, gun
  0.1 and 1 degree, crown 0.07): its worn pieces hang beside it (wornLooks) and its moving looks move and burn as the
  body's (`EquipmentWearController.StandIn`: a crown already formed, its fire and light; anything else on the root is
  put on its Head or Torso), and it is posed by BodyPoseController (`Adopt`, `Ahead`), walking out empty-handed (the
  user's pick) and drawing a copy of the body's gun over its last two steps (`DrawFromHands`: from where its arms hang,
  never raised from low; the hand back waits for it), held as the body holds it. **A pose's turn
  on the RootJoint's C0 swings a pod clip's walk** (it carries the torso 6 studs in the Transform): the gun's stance
  turned it 2.6 studs aside, so a travelling body (`Adopt`'s `isTravelling`) has the shift that undoes it in its C0
  (`Motion.Pose`). Moving the root instead left the legs 2.6 studs off, posed against it. The body takes over hidden (`BodyPoseController.TakeOver`:
  the gun up, aimed ahead as the copy's), and the copy gives way only once it has been posed through a physics step
  (`TakenOver`): the arms' Transforms show only after one, and a body shown at once held its gun 51 degrees off.
- **`dropPodShow`**: a pod's moves by times on the caller's clock (`LandAt`, `Open`, `Shut`, `Lift`, `Timer`), on the
  upgrade pod's effects (`upgradePodFx`, `meteorFx`) and sounds: the `Events` group's `DropPod*` cues, its own, and the
  upgrade pod's `Pod*` for what both do. A scene steps those effects at scale 1: the match's clock is held while it
  plays.
- **`rest`** (console) opens a rest now, to try it.
- **Not done**: a body bigger than an avatar (`TClass.BodySize`) sits by the same root (a clip's slide does not scale); a
  late joiner sees the pods fall again; the tutorial itself.

#### The missions' story scenes, played as they were filmed (`Client/Utils/storyScene`, 2026-12-24)

A scene is made as a film first (`Assets/cinematics/trex_story/`), and what the user passed is exported, never rebuilt: `game/export.py <film>` writes
`storyScene/Scenes/<Name>.luau` (lens at 30 keys a second, light, cover, lamps, crystals on their ways, what lifts the floor, bursts, effects and sounds at their seconds, all in the
stage's own frame), his bones as `game/bodies/<Clip>.npz` (one clip a scene, `Animations.Enemies.TRexStory`) and what stands still as meshes.

- **Who does what**: `StoryScenesCore` (shared) has each scene's length, its stage on a map and where the boss stands as an entrance ends (the numbers of `game/checks`: change both). `StoryScenesService` holds the match, `StoryScenesController` clears the picture
  round a scene (HUD, crowd, squad, music, skip), `storyScene` is everything inside it. `Play`, `Stop`, `Warm`, `IsReady`, `Refresh`, `IsPlaying`, `BarShare`, `RootOf`; `Stop` and the end give everything back in one call (light, lens, holes, his Idle where the scene left him).
- **The opening waits for nobody, the first wave for everybody** (2026-12-26, the user's): the opening and the pods play as soon as the first of the
  squad is in (1 s after, for one a moment behind; up to 5 s for somebody with no body yet), with everybody's body in them, a body being the server's
  before its client has loaded. One still loading is *behind* (`MatchService`'s `behind`): held and unhurt where their pod left them, told of nothing
  of the run (`Utils/watching`: scenes go to who watches and only they vote to skip one), and let in once no scene is on (`settle`), their view
  opening on their own body, with no arrival (`Squad.Behind` on the Meta network, the main one having no id to spare; `MatchController.IsBehind`,
  `HasNoArrival`; `PodController`'s `takeOver`). The rest walk the map under WAITING FOR SQUAD, a fall stood up again and nothing of the run's sold,
  until all are in, and the first countdown begins. One who never arrives is waited for 45 s from the server's start, one who never finishes loading 45 s
  from theirs, whose body then takes its chances (held on, the squad could never be wiped). Who connects after the landing is stood by a teammate
  (`PodService.StandBeside`). **An opening that leaves monsters standing leaves none with somebody behind**: they come with the wave.
  A copy in a pod goes with its player (`Arrivals.Step`, `PodController.OnPlayerDisconnected`). Never the tutorial's run; one started over has everybody
  in. The records' kind (Solo, Squad) is settled as the first wave comes. `tools/lune/storyscenes.luau` and `storyscenes_landing.luau` play it.
- **A scene is over early only when another has taken the lens** (`CameraController.IsScripted(step)`, 2026-12-26): asked of the time alone, one
  frame longer than 0.5 s ended the opening for whoever had it and gave them their own view while the server still held the match. Seen with two players in
  Studio, and with a freeze made on purpose after the fix: the scene plays on.
- **A run fetches what it opens on first, with the line to itself** (2026-12-26, the user's): the opening's scene, the pods and, under a rock
  roof, what they drill in through (`MatchController`'s `OPENING_GROUPS`), 6 s at most under the loading screen (`LoadingGate.IsOpeningOwed`), then the
  rest a group at a time in the order it is wanted (`FETCH_ORDER`: the hands, the monsters, the first wave, the mission, the events, the boss, the
  stall). All at once they shared the line. A run with an opening does not wait for the UI's images; a late joiner waits for no opening. The boss's bank
  comes long after it, so **a scene fetches the kits it throws itself** (`kitPictures`: a new kit goes in `HIS_KITS` / `HER_KITS`).
  `tools/lune/fetchorder.luau` plays the order.
- **A scene starts once every client has it** (2026-12-24, the user's: nothing may come in untextured or unheard in the middle of one). A client says `Missions.StoryReady` as the scene it made ahead is built, painted and heard (`storyScene.IsReady`);
  `BossIntroService.PlayScene` sends `StoryScene` and holds the match, and `StoryGo` starts it: in the same frame with everybody ready (no black at all, in Studio), else as the last one is, `StoryScenesCore.READY_SECONDS` (4) of black at most.
  Whoever is under their loading screen holds nobody. One nobody foresaw (`mission scene`) is made in that black: 2.2 s of it in Studio. **So what a scene draws or plays must be among what `Warm` lists**, or ready does not cover it.
  Its sounds are a bank, which `Refresh` leaves out: `storyScene.Refresh` fetches the lost ones again every 10 s until it plays (`warmAssets.Next`). A cue a long frame passed by joins where it would be by then, never dropped (`stepSounds`).
- **One real-time clock** (`os.clock`), since the match is held under a scene. What steps a kit on the match's clock reads `storyScene/Live.IsOn` (BossController for trexFx, EnemiesController for mummyFx).
- **The camera's `Focus` follows the lens**: `fxBudget` thins by the distance from it, and with it left on the player half of every burst was missing, all of them in the scene that plays far over the map.
- **What stands on the sand finds today's floor** (`storyScene/Ground`): the films were made on the dig of 12-18, whose pit was narrower. Lifted blocks go down its steps, a crystal whose floor is gone stays away, pods and the dead stand on what is there. `game/film.sh` films on the map as the place has it (`game/map/`): cut it out again when the dig changes.
- **Nothing thrown lands on a floor that is gone** (2026-12-26): `boreHoles` tells `Global/Client/Utils/floorGaps` of every open mouth, and `thrownPieces` and `brokenFloor` ask it: a chunk over one falls in, and no slab comes up out of it. It was so for the pods' and drills' holes too.
- **The weapon pad is out of the picture under a scene** (`WeaponPadController`, `StoryScenesController.IsPlaying`; kept whole, as made again at its end it was one long frame). **A pod in an opening opens square to the way to its `Stands`**, outward: with its door away from them, the first thing a player saw was their own pod with the wave behind it.
- **What a phone draws**: loose grains are emitters with the film's own numbers, the lifted floor a pool of 49 / 96 / 300 blocks by tier, his print one model of six meshes, the violet field 8 / 14 / 24 clusters, one small crystal in two or three left out, every other picture of the green running through him, no lamp's shadows. Of hers: half of the broken slabs and pebbles, two in three of the grains drawn in and of the glitter, the lamps of the crystals that blaze up at her death (their glow stays).
- **The Spider Queen's six** (in since 2026-12-24) go through an exporter of their own, `Assets/cinematics/queen_story/game/export.py` (the T-Rex's tracks and Luau, her films' own parts), and the same player. What a scene may have besides his fields, all optional
  (`storyScene/Types.luau` says each one's shape): `Story` (the folder of its models and clips; `TRexStory` without one), `Bodies` (each its clip, rigs, seconds, its meshes' own glow and tone; her shell and the great web are bodies too), `Crew` and `Young`, `Silk`, `Signal`, `Den`, `Rings`, `Glows`, `Softs`, `Voices`, `Gleams`,
  `Chunks` / `Pulls` / `Glitter` (loose parts, `Chunks.luau`), `HidesMap` (the map's silk), `HidesRock` / `Cuts` / `Lanterns` / `Crystals` (the map's rock, floor, lamps and hung crystals: `Rock.luau`, all given back in one call), `Field` with `Up` / `Palette` / `FieldShine` (crystals on the rock of a scene with no map in it: the T-Rex's den in `CrystalOpening`), `Under` (seconds the map's sea sheets are out of the picture: `CrystalOpening`'s lens goes down his hole, a `DenShaft` of `boreHoles`, which stands open from the start with nothing across it), a pod's `HeardFrom`, `HasDusk = false` (no dig's dusk under it: `Light` has every number).
  - **Both bosses' films were lit Realistic, the place is Soft** (no shadow, no angle to a surface: her lamps burnt her white, his heart flooded the floor green). Each exporter gives every lamp, the lanterns and the crystals the share that brings the same light onto the picture there
    (`Assets/cinematics/soften`, asked by each kit's `game/soft.py`: about a tenth of the film's, nothing for one behind the boss). Worked out again by itself once the film's lens, lamps or bodies change; `python3 game/soft.py <film>` for her brightness beside the film's, a second at a time.
  - A clip has all of a body's travel on its bones; its root stands still (`Root`). Her entrances play on rigs of the scene; the match's body waits 400 studs under the stage and is put in its Idle at `EndsAt` under the last black.
  - A film may open later than its scene's clock (m2_entrance at 0.45): the exporter cuts every track and second there, once.
  - **Her openings keep the film's places for the pods** (`HasOwnPlaces`), however few come: the lens flies between them, and the map's place for a squad of one is on its way. A jolt and a lamp of a pod's (`Pod`) are gone with it.
  - Every loose part of a scene is a `Piece` (`storyScene/Piece.luau`: held still, found by nothing, parked under the map until it is moved in): never `Instance.new("Part")` in a module of its own.
  - **A scene's last sound rings on into the black** (2026-12-26, the user's; both bosses'): the match is held for `StoryScenesCore.HeldSeconds`, its picture and its `Ring` (1.8 s; 3 after the
    cracked shell), the screen black and the music down all through the ring. What is still heard stays whole for a third of it, thins out and is gone just before the black lifts (`storyScene`'s
    `hush`). A skip fades all of it with its own fade to black (`storyScene.Hush`); one stopped any other way, over 0.25 s.
  - To add another boss's: a line in an exporter's `SCENES`, an id in `EStoryScenes`, an entry in `StoryScenesCore`, its folder's name in `Story`.
- **Check it offline**: `game/film.py <film> [seconds]` plays the game's own module in ror and lays it beside the film (`TIER=1` as the weakest phone; `game/said.py <Name>` the cues it asked for, what it left in the world). His clip is posed there from the exporter's frames: the uploaded clips and rigs are only seen in Studio.
  Hers is `Assets/cinematics/queen_story/game/film.py` (also `PODS=1` a squad of one's, `CHECK=1` under ree: made ahead, joined late, stopped half way, the map as it was after it).

### Enemies and navigation

The rules are in CLAUDE.md; this is the detail behind them.

- **The rig** (`TData.TEnemyModel`, Models.md section 7): bones `Root` > `Torso` > `Head` > `Hair` / arms / legs; clips
  are a shared set named by `TEnemy.AnimationSet`. A fade asked of `EnemiesController` becomes an inertial blend, and
  every one-shot is watched to its end. The rig scripts (`tools/rig/`) still paint the anime zombie: the stud look is a
  new paint pass.
- **The horde is the mummies** (2026-12-14, Models.md 101; data in `Data/Enemies`, their clips Animations.md 55): the
  Mummy (the Basic, five looks), the Tomb Cat (Fast), the Croc Brute (AoE), the Exploding Statue, the Sarcophagus
  Guard (the waves' slow, tough body in the Heavy's place), the Embalmer, the Cursed Priest and the Stone Colossus (a
  miniboss, rare), and since 2026-12-24 two dinosaurs of the T-Rex's (below) in the places of the Falcon Diver and the
  Fossil Guard. The Heavy record is off until the Heavy form is built (PlanEnemies.md 4).
  - **Looks** (`TEnemy.Looks`): a body wears the look its instance id picks (id mod the count), so nothing is sent;
    the client keeps a look's templates, reserves, parked pools, lifts and ragdoll rigs apart by a rig key
    (`EnemiesController`'s `rigKeyOf`: the type's id plus the look's index times 65536). `ModelName` is the first
    look, and what is measured (aim, view) and shown.
  - **The rise** (`TEnemy.RiseSeconds`): `EnemiesService.Spawn` starts the body winding up attack 0 (none) for its
    Spawn clip's length less `RISE_WALKS_EARLY` (0.6 s, the clip's settle into its Idle), so `enemiesUpdate` holds its
    walk and starts nothing, `stagger` skips it, and at 0 it goes at once (no recovery); the client's walk or blow
    blends the clip out as it takes over (`Tomb.Release`). Held to the clip's end (2026-12-14), it stood a tick, a
    packet and a fade after its settle: the user saw it wait before walking. The client plays its Spawn clip from where the rise is when it is first shown (owed through
    `Loops` while the clip still loads), with sand from `Client/Utils/mummyFx`. Every mummy type rises, the treasure
    mummies and the dinosaurs too; there is no drop or fade-in any more (2026-12-14: no arrival writes a mesh's
    Transparency, so none rebuilds a cluster), and a body with no Spawn clip (a spiderling, an egg sac) comes with what
    brings it.
  - **Ready before the first of a type** (2026-12-14: the first mummies came in untextured, their paint snapping on,
    and stood up straight while their Spawn clip loaded): `warmAssets`' Game place stages a copy of every model under
    `Models.Enemies` in the scene (PreloadAsync skips a SurfaceAppearance) and fetches every clip set, and
    `EnemiesController` builds each look's template one a frame from its start (`unbuiltRigs`, inside the clone budget;
    the reserves still fill only for types that have come).
  - **A guarded front** (`TEnemy.FrontGuard`): `EnemiesService`'s `scaleOf` takes that share of a blow whose player
    stands within `EnemiesCore.FRONT_GUARD_COS` of the way it faces; the client sparks off the lid and does not
    flinch it for the same test (`Tomb.IsFromFront`).
  - **Unstoppable** (`TEnemy.IsUnstoppable`): never staggered, shoved, carried or thrown (`stagger`,
    `EnemyMovementService`'s `isMovable`).
  - **A crowd body's Pounce** (the Pterodactyl's): an area attack `enemiesUpdate` starts at its target (`MinRange` holds
    for a crowd body too); `EnemyMovementService` carries it from `LeaveShare` of the wind-up onto the warning's middle,
    landing as it resolves (a carried body is not held still by its wind-up). `KnockUp` throws whoever it catches.
  - **A flier** (`TEnemy.Flight`, the Pterodactyl; 2026-12-14): its `Position` is in the air, so shots, aim, the hash and
    the drawing all find it there with nothing new on the wire. `enemiesUpdate` walks its feet down the ground's
    flowfield (`TTick.Floors` keeps its floor: every level question asks its feet, never its height), lifts it by
    `flightLift` (its cruise plus a spread from its id; higher through its Pounce's rear, then a dive that speeds up onto
    the floor; on the floor for `StunSeconds`, read off its negative wind-up; on the floor through its rise), climbs at
    `Climb`, ignores bodies below it, and circles its target at `Orbit`. The client tilts it (`Client/Utils/mummyMoves`'
    `Tilt`): leaned by its speed and banked into its turns; level through its Pounce, its stun and its climb, which its
    clips have whole.
  - **A crowd body's Charge** (the Guard's): `EnemyMovementService.startRush` measures the line it can run
    (`runLength`, cut by a wall or a drop), shows it as the warning (`Delay` plus the run), then carries it down it at
    `Speed`, throws every player in the warning it reaches (`Bosses.Knocked`), shoves the crowd out of its lane, skids
    and stands `HoldSeconds` facing the run (`TTick.Locks`: no walk, no turn, no attack). The warning resolves on
    nothing: the run did the hitting.
  - **Keeping its distance** (`TEnemy.StandOff`, the Priest and the Embalmer): it holds within `Hold` of its target
    when the path is about the straight line (`STAND_OFF_CLEAR`), walks back inside `Back`, its face on its target. **A
    creature that does (the Bent Miner) also needs to see them** (`TTick.IsBlind`, a look every half second, on
    `EnemyMovementService`): with a wall between, it stood at its distance, never spat and never moved. For the same reason
    it backs along a wall instead of into it (`wayBack`) and comes round the crowd only while it sees its target. **Just
    round a corner** (`CORNER_TICKS`) it goes straight on for 1.2 s more before it stops, and backs off from nobody for 5 s:
    it stopped half out of the corner, or backed in behind it again, and went to and fro there for good.
  - **Never held by a wall**: a body between two ways round of the same length takes one of them (`fieldDirection`), a
    corner beside a one-cell way pushes nobody back out of it, and a body that wants to walk, has nobody in its way and
    has gone nowhere for half a second is held off by the walls by less and less until it is through (`HELD_FROM`; the
    grid says every open cell can be walked). **One that keeps its distance and stands to no use** (no sight of its target, or
    nearer than it backs to) about one spot for 2.5 s without an attack lets its distance go and walks at its target for 4 s,
    to bite if it can (`IDLE_FROM`, `CLOSING`; a corner it backed behind, saw round and backed behind again held it for good);
    10 s of it and it goes under the floor and climbs out near a player, as the bodies behind a crowd do (`RoundService`'s
    `isStranded`; not the Web Spinner, which cannot climb out). `tools/maps/loners.luau` after any change to a map or to this.
  - **A Wrap** (the Embalmer's): `EnemyAttacksService` keeps a grave where each raisable body a player killed fell
    (`TEnemyAttack.Raises`, 14 s, 48 at most); a wrapper walks to the nearest within 45 studs (`TTick.Goals`, set by
    `EnemyMovementService`'s `seekGraves`), and a free one in `Range` of graves winds up to `Count` of them for `Delay`;
    they rise as bodies of their type at its strength, `Tags.Cursed` (no pay, no grave). Killed first, none rise.
    The client loops its clip and lays linen strips out to the corpses it shows.
  - **What a warning's caster does on it** (2026-12-14): `Enemies.Telegraph` names its caster, and
    `TelegraphController.OnShown` hands it to `EnemiesController`, which times the mummies' moves through
    `mummyMoves` (a Priest's orb thrown at `ThrowShare` of the wind-up, its clip sped so its blow is the throw; the
    Guard's kicks and skid; a crowd Shockwave's stamp). Their effects are
    `mummyFx`'s, filmed in `Assets/effects/mummy/preview.sh`.
- **The dig's two dinosaurs** (2026-12-24, `Assets/models/Enemies/Dino`: STATUS.md, INGAME.md): creatures (`TEnemy.IsCreature`: kinds in
  `CreaturesService` and `CreaturesController`, a Death clip in place of the ragdoll), their effects `pteroFx` and `longNeckFx` on the family's
  `dinoFx` (a new one of the family throws its own layers through `dinoFx.NewThrower`, its rocks through `ThrowRocks`, its light through `Flash`), their times in `Shared/Utils/pteroTune` and `longNeckTune` (the clips' own); a move that lays a body down changes what a gun hits of it through `Shared/Utils/setAimPieces`, on both sides. Checks: `tools/lune/creatures_dinos.luau`.
  - **The Pterodactyl** (id 17): its dive sticks its beak in the floor for `StunSeconds`; killed there it falls by `DeathStuck` (its kind's `FallOf`), in
    the air straight down in `pteroTune.FALL` seconds (`corpseToss`, isFlier).
  - **The Long Neck** (id 6): three moves of its own (attack Kind `Own`), each holding it to its clip's end; one throws at a time; while its head is
    stuck its aim pieces are `longNeckTune.STUCK` on both sides.
  - **It comes on set rounds** (`TEnemy.Visits`, RoundService's `oweVisits` and `nextBody`): rounds 28, 33, 38 and on, one, two from 48, in the place of
    a wave's body, never with 2 of them alive nor with a boss coming or up. `SpawnWeight` is 0.
  - **A type's first wave always shows it**: `oweVisits` owes one of each drawn type as the wave of its `IntroRound` opens, first out of the floor
    (a rare one's own draw left it unseen half the time); with a boss coming or up it waits for him. `tools/lune/deepwaves.luau` checks it.
  - **The T-Rex raises it as his guard**: as many as make `Count` (4) stand, at `TEnemyAttack.Raised`'s share of its health, damage and Gold and with
    no shards (`BossService`'s `raisedOf`: a record of its own on the body), so the shield asks what the Fossil Guards did (90 health each).
- **What the crowd sounds like**: each type has its bank (`Sounds.Enemies.<Type>`). One body in view groans every 1.6 to
  3.4 s; an attack's wind-up is its type's `Attack` or its own (`TEnemyAttack.Sound`), swings and leaps thinned to one every
  0.25 s. `Tomb.Say` plays it as the body's one sound (`Client/Utils/bodyCues`): its next takes the last one's place (the
  Guard's charge, run and skid), a held match holds it, and it dies with the body. `riseCues` plays the climbs on the same
  module, a few at once. `hordeFeet` is everybody's feet (two loops and the nearest few's steps) and, apart from them, a
  type's own (`TOwn`: the Colossus's and the Long Neck's steps, the Pterodactyl's wings). A warned blow lands with its shape's sound
  (`TelegraphController`'s `Blow`) or its own (`BlowSound`, set through `SetBlow` as the warning is shown). How they are made:
  Sounds.md 8. Checks: `tools/lune/hordefeet.luau`, `risecues.luau`.
- **Parking rigs** (`EnemiesController`'s `retireRig`): in the scene the crowd's skinned meshes are drawn as shared
  FastClusters, and destroying one rig or parenting a new one rebuilds its cluster (measured 2026-12-07, 60 rigs:
  ~4.6 ms a destroy, 3-4 rebuilds a new rig), where parking it (Root far away, clips stopped at once, bones at rest,
  Highlight resting) and taking it back for the next body of its type rebuilt nothing. A parked rig keeps its
  Highlight, so it holds one of the 255 slots and is the first to give way (`evictParked`). Bosses, bodies on leg IK and
  egg sacs are destroyed as before. A mesh write's rebuild stays above 0 too: the arrival's fade paid it every frame
  until the climb out of the ground replaced it (2026-12-14).
- **Corpses**: a kill ragdolls (`GlobalClient/Utils/ragdoll`, which the lobby range's dummies use too), colliding with
  the floor only (raycasts at `Workspace.Arena`), then sinks and is destroyed; `MAX_CORPSES` caps them. A corpse keeps
  its own Highlight, the kill's flash fading into ash (`stepCorpseHighlight`), the first to give way at the cap: a rig's
  texture is a `TextureID`, so nothing else can tint it. An **overkill** (a blow worth 4x max health, decided by
  `EnemiesService`) bursts instead into bricks in its own colours (`TEnemy.Pieces`), one big one thrown over the rest (`enemyImpacts`' `throwHero`).
- **A boss under fire** (VFX.md 41): no flinch, no last-few outline and only a faint tint a blow; each bullet's light
  and sound land where it goes in (`EnemyImpacts.EmitBossHit`, from the client's own bullets), and the body reacts at
  each quarter of its health (`BossController.hurt`) and falls in slow motion (`TimeService.SlowMotion`).
- **The Crystal T-Rex on the client** (2026-12-24): `BossController/Crystal` plays `EBossMoves` 19 to 27 and his own attacks; his bite, charge, dive and executions are the T-Rex's (`Execution`'s `setOf`), the Broken T-Rex is the T-Rex in every test (AnimationSet `TRex`). What he wears comes from
  `EnemiesController.BossStates` (the number `EnemiesService.SetState` sends, and `Added`'s form for who is shown him late); an event dresses him on its own beat, a state no event explains 0.12 s later. New on `EnemiesController`: `SetGait` (another Idle and Walk of his set, blended over), `PaceClip` (a
  loop sped to his heart), `TakeBody` / `OnBodyTaken` (a story scene takes a living boss's place: his later `Killed` draws and sounds nothing, though `OnEnemyKilled` still fires), `HideCrowd`. His ground lift is read off his Root, not the model's height, which his armor adds to. VFX.md 130.
- **Boss turns** (2026-11-28, spinning "looks pretty cheap"): it goes the way it faces (`enemiesUpdate`, never crabbing
  down the field's way with its face lagging), and a turn of 50 degrees or more where it stands is stepped on its turn
  clips (`BossesCore.TURNS`, `BossService.beginSpotTurn`, `EBossMoves.Turn`), Root yawed along the clip's own curve on
  both sides; the side is picked by room for its head and tail (`turnWay`). A turn on the spot is smooth: a skid's
  judder (ChargeTurn) is not a model for it. Animations.md section 16.
- **Boss warnings, measured**: a 22 stud/s player reacting in 0.3 s with 0.1 s of ping clears the worst spot near death,
  and one standing or strafing on is hit (a move that cannot catch either leads its target: `TEnemyAttack.Lead`).
  Wind-ups never go faster than `TEnemyBoss.WindupTempoMin`; the late fight grows by cooldowns. A run's warning is drawn
  as far and wide as it hits. One exception, the user's: the web the Spider Queen throws from her line is in the air by
  its distance (`BossesCore.WebDelay`), so a player standing near her has next to no warning; still measured, per
  distance (`tools/lune/boss.luau`). PlanBosses.md, "Every warning is a dodge", has the method and the T-Rex's numbers.
- **The nav grid** (`ArenaCore`): bakes `Workspace.Arena` by raycasting once per match into up to 4 floors per 2-stud
  cell (decks, bridges and the ground under them), then links floors (step up 2.5, drop 8, no corner cutting). A floor
  too high to step onto below head height is a wall. `Blockers`, `Caps` and any part players cannot collide with are
  not floor.
- **NavService** floods one flowfield per living character plus one for all barricades (Dial's algorithm, all floods
  together 2 ms of a frame, into a spare buffer shown when done: never keep a field's `Dist`). "Nearest" is path cost,
  so a player on a deck reached by stairs is as far as the stairs make them.
  `enemiesUpdate` steers down the field, refuses any step onto no standable floor, and goes straight when point-blank on
  the same level. A lower cell its route does not go down into is a wall while nothing shoves it (so a stair's open side
  never sheds its climbers), but a diagonal step down with open floor on both sides of it is inside the floor and open:
  walled, its corner and a stair's side wedged a Heavy walking down beside the side for good, and the crowd behind it
  (2026-12-12, `tools/lune/stairs.luau` on the Baseplate's tower stairs). A body standing on others' heads walks off
  them, away from their middles (a quarter turn or back where that way is walled): dropped off a stair's side onto the
  crowd round a player, it stood there for good, out of reach of everybody.
- **The crowd's spacing** (`enemiesUpdate`'s contact, 2026-12-14; `tools/lune/swarm.luau`): a Mummy is drawn 4 studs
  wide on a CollisionSize of 2, and a push that every body kept walking into packed 255 of them 1.9 studs apart (19%
  of each body seen from the camera). Now the bodies round their target (`FRONT_REACH`) stand shoulder to shoulder
  (`FRONT_GAP` 1, so as many swing as before), and every body that has to ease off for one of them joins the QUEUE:
  it keeps `CROWD_GAP` (3) from queued bodies and gives up only the speed it closes on them at (their last step's
  velocity is on their hash record), so the crowd round a player spreads outward 5.5 studs apart (90% of each body
  seen). A stream on its way through a gap or up a stair is no queue and pushes as it always did: kept apart there,
  a wave passed a gap a third as fast (`sim.luau`). Separation never pushes a body back against its way (a queue waits;
  it does not walk back to the map's edge). A prop (no speed) is pushed against at `FRONT_GAP`, never yielded to; a
  body on an errand (a focus, a flee, a goal) never yields, counts as the queue to the rest, so they give way, and
  weighs `ERRAND_WEIGHT` times its mass to them.
- **The crowd surrounds** (2026-12-14, the user's video: the back of a crowd that came from one side stood behind it
  all along). Two layers. A body a queued body stood in front of on its last step (`record.blocked`) turns its way
  round the crowd by up to `GO_ROUND`, to the side of its target away from where the crowd round them stands
  (`crowdWay`), and walks in once nothing queued is in front of it. And each character's field keeps a second cost,
  `CrowdDist`, where every stalled body of the queue heats its floor (`NavService.Congestion`, fading each tick) and a
  step onto it costs that much more, flooded twice a second (`NavService.RefloodCrowded`), so the crowd routes round
  itself to the player's open sides and other ways in (Pentheny, Game AI Pro 2 ch. 17). A boss, an unstoppable body
  and a body on an errand walk the floor's own `Dist`, as every other reader does. Measured: a crowd from one side
  ends 0.03 one-sided round a standing player (0.25 kept straight), 0.01 to 0.08 on the Baseplate (0.18 to 0.25), and
  a player walking one way 0.21 (0.54). A walking body of `SHOVE_MASS` (4) times a neighbour's mass coming on at it
  shoves it aside at that speed, past the walk's smoothing (only the part along a body's way carries over a tick) and
  the never-back rule: a Colossus ploughs, an errand gets out of a full ring, and a Guard standing in the ring shoves
  nobody out of it.
- **Crowd mass** (`TEnemy.Mass`, on each body's hash record): of a push between two bodies a body takes
  (2 m_other / (m_self + m_other))^3 when that is under 1, and it yields only to a body of at least a third its mass,
  so a Stone Colossus walks through a wave at 5 of its 6 studs a second (1.2 before, never reaching the player).
- **The crowd's flow** (2026-12-14, `Utils/crowdFlow`, RoundService's `flowCrowd`; PlanEnemies.md section 6): a wave
  body more than 45 studs from every player, no 4 studs nearer its nearest one in 4 s and unhurt, on a way round them
  (of 8, the bodies within 90 counted) holding 8 more than the emptiest or 110 studs off, goes under the floor
  (`EnemiesService.Burrow`: held `BurrowSeconds`, clients told by `Enemies.Burrowed`, its set's `Burrow` clip near the
  camera, a plain sink past it) and comes up 35 to 55 studs from that player the way with the fewest bodies, leaning
  toward their run (`EnemiesService.Resurface`: an `Added` with isArriving, its Spawn and rise), the same entity and
  id with its health. At most 2 every half second, the farthest first, each taken off its way's count. Bosses, event
  bodies, fliers and stand-off types never go. Measured (`swarm.luau FLOW=1`, three seeds): a standing player's stuck
  bodies 67 to 44 and 183 to 199 within 45 studs; a kiter's stuck 49 to 36 with blows 3.7 to 3.9 a second; a player
  running back and forth while killing takes 1.17 blows a second (1.2 with no flow): a body comes up leaning toward the
  player's run averaged over 2 s (`steadyRuns`), so a run that turns back and forth leans nowhere (0.8 before that).
  The wave's spawns stay a random way: spawning them the thin way measured no better.
- **The run's pacing** (2026-12-14, `Utils/director`, RoundService's `stepPaces`; L4D's build-up, peak and rest): each
  standing player has an intensity (a blow adds 2.2 times the share of health it took, a fall 1.6, bodies within 12
  studs up to 0.06 a second, fading 0.16 a second) and a phase. A build-up that reaches the difficulty's `PeakAt`
  peaks `PeakSeconds`, then rests `RestSeconds` (longer while still intense). What it changes is what comes at the
  player, never a body's numbers or what they spent: resting, the wave pours `RestPour` as fast round them, bodies
  taken under come up on the spawn ring instead of near, and the crowd round them hunts one difficulty down
  (Normal: no tactics, `TargetTactics` in the tick); a calm build-up (under `CalmBelow` for `CalmSeconds`) pours
  `CalmPour` as fast and hunts one difficulty up, and after `SurgeAfter` a surge: the farthest stuck bodies go
  under and, with the wave's owed, climb out together in a ring 26 to 36 studs round the player 1.5 s later, the
  floor rumbling and the camera shaking (`Rounds.Surge`, `Client/Utils/surgeShow`). None before wave 6 or under 40
  bodies alive (`SURGE_FROM_ROUND`, `SURGE_CROWD`): it is for a swarm, where far bodies going under are lost in the
  crowd; the user, 2026-12-17, saw a few sink on wave 2 and read it as a bug. Its mercy (a `CharacterService`
  guard): what a blow takes below `MercyBelow` of the bar counts `MercyShare` (Normal 35% and a half, Hell none).
  The music's Tension layer follows the phase (`Rounds.Pace`, MatchController: up at a peak, half at a rest).
  Measured (`swarm.luau DIRECTOR=1`, a player kiting at 16 studs a second, 6 kills a second, 12 a blow, three
  seeds, two minutes each): build-up 55 to 80% of the time, peak 5 to 13%, rest 15 to 32%; under 35% health 19 to
  41% of the time where it was 17 to 29%, and downed 0.5 to 1.5 times a minute where it was 1 to 2. A kiter at 22
  studs a second outruns it all (surges included): the crowd's speed against Speed, not pacing.
- **The Banner Bearer** (2026-12-14, `Shared/Core/BannerCore`; PlanEnemies.md section 4): one wave body in 30 of a
  type with a mount comes carrying its family's standard, from wave 4, at most 3 at once (`RoundService.rollForm`,
  `Tags.Banner`, the form in `Enemies.Added`). Bodies within 18 studs of a bearer, itself too, walk 1.35 times as
  fast (`tick.Hastes`, speed and every cap with it). Every client draws the one standard MeshPart
  (`Models.Enemies.MummyStandard`, Models.md 104) on the bearer's Torso bone each frame, outside the rig
  (`Client/Utils/bannerShow`, held in EnemiesController's `Tomb` for the 200 locals), so it sways, sinks and climbs
  out with the body; killed, it topples away from its killer, clatters and fades.
- **Area weapons, events and abilities for the spaced crowd** (2026-12-14; the user: they must still take a big piece
  of the crowd, kills being what is felt). Every gun's blast, chain jump, stuck bolt, puddle and `AreaScale` (every
  spell gun's Core reaches and radii: the Whip, the Axe, the Dice, the Eye Book, the Guitar, the Shark, the Skull
  Staff, the Spatula) is `PassivesCore.CROWD_AREA` (1.25) bigger, laid on with the holder's passives (`Shape`), drawn
  as dealt (the Fireball's, the Boulder's and the Whip's controllers shape it themselves); a bullet's hit radius is
  not an area. The events grow instead of paying less, measured against the crowd as committed before the spacing
  (`swarm.luau PLATE=` and `CIRCLE=`): the Crusher twice as big (`crusherTune` SCALE 11/4, the plate's pad a stud
  more a SCALE: about 100 bodies under it at most, as before; its button's aim box with it; its model painted
  for it at 22 pixels a stud), the Hot Potato's blast 18 to 26 (56 bodies at most, its prize back to
  30 kills), the Boulder Run 4.5 and 0.45 a step with 1 to 3 past it by its speed (a step every 3 kills: a ball cannot flatten a
  crowd a quarter as thick as it did without being several times as wide). Abilities: the Decoy's lure 32 to 44 and
  blast 12 to 18 (its levels with them; `decoyFx` grows its blast's particles to the data's radius), the Orbital
  Cannon 22 studs a second for 8 s (16 for 4, its size kept), Big Bite, Frenzy and Potion Toss 1.3 times their
  radii. The other abilities' areas are drawn from their own effects and are not grown yet.
- **How cleverly the crowd hunts** (`Utils/crowdTactics`, by the run's difficulty through
  `EnemyMovementService.SetDifficulty`; console `tactics`): every prediction is in seconds of the target's run,
  smoothed over 0.35 s, along the arc they are turning (`CharacterRuns`, `CharacterTurns`), so it holds at any speed
  (Speed caps the walk at 30.8). Feet are where the player stands, never led: the swing is judged there. A share of
  bodies starts its swing when the run will carry the player into its reach as it lands (`passby.luau`: a runner
  going past a Mummy is hit 7% of passes before, 70% on Normal, 100% on Hell; one who turns away as it starts is
  not); a body with a clear line cuts a runner off up to `Lookahead` seconds ahead (none when it is already ahead of
  them, Reynolds' pursuit); a warned attack on a target goes where a runner who keeps on will be and its partners
  take the other escapes in turn (stopping, either turn), never two on one spot and never the way back,
  and none of them while where the run leads is out of its `Range`, which has to be past what a runner covers in the wind-up
  (`warnings.luau`: a moving player was never hit before); a long wind-up round the body starts as a runner comes on
  (the Colossus's slam); a Charge turns up to `ChargeLeadDeg` toward where it meets its target's run. Every lead, the bosses' too, goes
  by `Utils/runAhead` (`EnemyMovementService.AheadOf`): the smoothed run is 0.35 s late on a turn, and it makes up for it.
- **The stream**: `Enemies.Positions` carries an `EnemyPacker` buffer, reliable and whole (an unreliable event's
  ~1,000-byte payload limit would force chunking): a 9-byte absolute record or a 6-byte delta from the last position
  sent, at most 2,299 bytes at 255. Both ends keep that last position per id (the server's per-player `sentQ` in
  `AOIService`, the client's `netBase`), written only by the stream; a body with no send time (`sentAt`) goes absolute.
  Bodies far from a player's camera are sent less often (every tick within 160 studs, the farthest a client animates,
  0.15 s to 240, 0.35 s past it), bosses always every tick (`OutEveryTick`).
- **Out of step**: a crowd body's idle and walk start at a point of their own and play a little faster or slower,
  both from its instance id (`EnemiesController`'s `Loops`; the range's rigs from `math.random`, `Rigs.Settle`), so a
  round that arrived together never moves as one. **A clip still loading reports a `Length` of 0**: a start point set
  then lands at 0 for every body, so it is owed and set the first frame the length is known (2026-12-14: every range
  dummy and every wave body idled in lockstep).
- **Animating**: within an animation distance and the nearest `maxAnimated` of those (the radius shrinks past the cap);
  the rest hold their mesh's rest pose (`holdStill` blends them out) and play no attack clip; one past the distance is
  drawn on each packet's spot and skipped between packets. Bosses and driven bodies always animate and are seen to 400
  studs. Every playing track is Animator work each frame (218 bodies, 420 tracks: 0.34 ms on a PC, ~20x on a phone).
- **A body with no packet for a second is parked and every clip on it stopped**, unless the client is driving it
  (`EnemiesController.Drive`). A boss the server takes out of the stream for a move (`Tags.Submerged`: under the floor,
  in the air) gets no packet meanwhile, so its driver holds it where the move ends until the stream is back (the
  Spider's `LAND_HOLD`): let go on the landing, a leap of a second or more lost its landing clip.

### What a client draws (graphics quality)

- **Hands with fingers** (`GlobalClient/Utils/fingerHands`, Models.md 130) are worn for signs only (rock, paper, scissors, a
  point, a V), one or two on screen, and removed after: four fingers and a thumb out of the arm's own square end, no wrist (a sign is turned by rolling the arm, `RollOf`); never everyday hands, never on a gun or a prop (the user's).
- **Worn pieces, class marks and the lobby's back gun are drawn outside the character** (`GlobalClient/Utils/wornLooks`:
  welded to the body, in `Workspace.WornLooks`), and so is a held Tool's model (`wornLooks.Hold`, in
  `Workspace.HeldLooks`, on the Handle's Welds; the Tool and Handle stay in the hand).
  - Anything that hides, fades or copies a body covers `wornLooks.Parts` too. A scene keeping a body out of view while a
    copy stands in for it calls `GlobalClient/Utils/hiddenBodies` (everything welded to it, its emitters and lights
    switched off, `fxBudget` throwing nothing off it, no glide cues; what is no scene hides it by a name of its own, as the Dragon Form does, and it is
    seen again once nobody hides it), and `copyCharacter` puts the worn ones back in a
    copy as its "Equipment" folder.
  - Anything that looks into a held Tool asks `wornLooks.ModelOf`, `ToolDescendants` or `CloneTool`, never `tool.Model`
    or `tool:Clone()`, and never puts the model back in the Tool to do it (the PlayerModule then shows it, undoing first
    person's hiding; `WithToolsIn` is the one way, for a `ScaleTo`).
  - First person's Humanoid holds only its arms (`Arms`), beside the gun. A ViewportFrame rebuilds on any glow write, in
    a Humanoid's model or not (cheaper outside). Models.md section 64 is where each kind of model lives and why;
    performance/17 the numbers.
- **A thing of many parts rides one part of it** (a rock of 38 pieces): every piece on a Weld to its heart, its C0
  written only when its place in the thing changes, and only the heart placed each frame (on a held tool's Handle, or
  anchored and moved in flight). A whole Boulder costs one write a frame where it cost 38 (`boulderFx`'s `setOffset`); a
  piece let go is anchored where its heart and offset put it. A piece made anchored never follows its Weld: unanchor it
  when it is taken for a hold.
- **Bursts**: VFX.md section 5 has `fxBudget`'s numbers. A boss kit throws its templates through
  `Client/Utils/kitLayers` (`Place`: a fresh copy a burst a frame; never keep what it returns); anything else that can
  throw one template from two places in a frame takes its copies in turn (`gunFx`, `enemyImpacts`). Four feet landing
  together ticked under one burst (2026-11-27).

### A party's bots (2026-12-31)

For players who do not want to play alone. ADD BOT stands over each black body of the queue (`Lobby/PartyBotsController`), for the host
alone and only while the party is open; at most three (`BotsCore.MOST`), and a real player who comes in takes a bot's place (their own bot's, if they are one).

- **Who**: the friend the host plays with the most, then the next one (`GlobalServer/Utils/botFriends`, the user's, 2026-12-31): by the waves they cleared together here
  (`TProfile.PlayedWith`, counted by `BotsService` as a wave clears), then, for friends nothing is counted of, in the order Roblox lists them (its own guess at the closest,
  as far as can be told: undocumented, but the user found theirs mostly right). One sent away comes back last. With no friend left, one of three
  recruits of ours, Ace, Juno and Brick (`BotsCore.RECRUITS`, `bravoFace` 5 to 7: Bravo's gear, never one of the four). Every plate and
  prompt says BOT. **A host with no friends at all who brought Bravo home (the mission's `IsDone`) can draw Reyes, Kane, Mira and Doc too** (the user's, 2026-12-31), each as
  likely as a recruit, never on Rescue Bravo itself, where the same four stand in their crystals (`BotsCore.HasBravo`). They are themselves: their
  own gun the whole run, never a class's hat (Human, so a Decoy), the mission's way of fighting (`gunners.BRAVO`), and no stronger than any other bot. The party's bots go in the pad's token, and PLAY AGAIN keeps them.
- **In the run** (`BotsService`; `Hands` its dap, throws, waves and dances): each has a random class of five and casts its ability
  (`AbilityService.CastAs`, weaker and rarer than a player's), and climbs the Common to Rare guns behind its player, never ahead. The brain is
  Bravo's (`Server/Utils/gunners`, shared with the mission's `Troopers`): follow, pick a target, fire. A blow is the player's it follows,
  0.15 of theirs a bot, their boosts counted once (`IsPlain`; Bravo's four in their mission are tuned with them counted twice), and so is the kill.
- **Beside the player, never behind**: their places are taken off the way the camera looks (`Tune.WAYS`); one between its player and
  the camera for a second takes another, their pods come down ahead (`PodService.PlacesBeside`), and a Stone Ward's statue is
  dropped only well ahead: all three hid the player in the first playtest.
- **Not hurt, not seen by monsters**, cannot revive, and does not keep a run alive. A run with bots is a Squad's on the boards.
- **Emotes** (`EmotesService.AddBot`, `PlayAs`, `AnswerAs`): a bot answers a held hand after 2.5 s, so a real teammate comes first, and
  holds out its own at times between waves. One lucky roll a turn for all the bots together.
- **Drawn** by `BotsController` on each client (`GlobalClient/Utils/botBody` the body, `allyWalk` the walk, shared with Bravo's), hidden
  while a scene has the screen. `bots <0-3>` gives them to the run going on; the live switch is `Bots`.
- Checked by `tools/lune/bots.luau`.

### The lobby

- **LobbyService**: pads under `Workspace.Lobby.Pads`, numbered by name order. The first player on an empty pad (walked
  on, or put there by PLAY) is its host and picks the mission, difficulty, size and access on the mission map (below); once
  it is made the rest join until it is full, when the countdown drops to `PadsCore.FULL_COUNTDOWN_SECONDS`. A player on a pad is anchored there until EXIT.
  The pads' rim and glow are built on each client (`LobbyController/PadArt`). **An empty pad asks players in** (2026-12-27, a
  player's note: nothing said to step on it): STEP IN TO PLAY and an arrow over it with no plate (`Party/Board`'s `invite`), and two arrows on
  the floor that stop short of its open side, a light running along them (`PadArt.Invite`, `Step`; none in the AFK world, whose rings
  stand there), all gone for whoever is on a pad. The two keep one beat (`PadArt.WAVE`, `Board.Step`): the letters hop along the words,
  then the arrow jabs down as the light gets to the pad. A plate with the count, and an arrow on the pad itself, were "a lot". Seen over the
  hall: `Assets/ui/party/pad_invite/mock.py`. **Stepping on is the client's word**
  (2026-12-15, measured in a Lobby playtest): its body counts as on once its feet reach the edge
  (`PadsCore.STEP_REACH`), its client stops it there and says `StepOnPad`, and the server joins it the frame its own copy
  of the body is within `STEP_SLACK` (held `STEP_WAIT` for a laggy copy). The server's copy of a body running at the
  lobby's 33 studs a second is 9 studs behind its client in Studio: the claim was refused, and the 0.2 s poll (inside
  the pad only) found the stopped body only once its 1.2 s stop ran out. 1.2 s from the stop to the seat, now 0.02.
- **The mission map** (PlanMissions.md section 3; built 2026-12-16, its flow played in a Lobby playtest by probe, alone):
  - **The trip** (`MissionMapController`): the view glides onto the pods (0.8 s), then is **cut to the planet in the dark**
    (`Client/Utils/viewDark`), and back the same way. Until 2026-12-16 it flew there, through the floor: measured frame by frame it jumped 26
    studs as the server moved the body, set off before its glide was done, from whatever way the player looked, and went through the pod.
    So: **a camera move in the lobby is the same from any start, and a jump is never drawn** (PLAY from across the place cuts too,
    `Shot.GLIDE_STUDS`). The lens stands `DEPTH` under the station looking straight down, the globe before it: this client's own copy of
    `Workspace.Planet` at a tenth (`Globe`), the place's one out of the world meanwhile. The ears stay at the pods (`SetListener`) and
    the world is not muffled, but **nothing of the bays is heard while the map is up** (`MissionMapController.IsOpen`, asked by
    `DropBayController`): they are not seen, and a party size picked there opens and shuts pods.
  - **The held shot** (`CameraController.HoldShot`) chases a place, a yaw and a pitch, never a point looked at (an eye passing it flips
    over). `HoldView` holds the view where it stands from the step onto the pad, before the server moves the body; a body moved over `JUMP`
    studs in a frame never takes the view with it; `CutToShot` is for the dark.
  - **The space behind the globe** (`MissionMapController/Space`, after Ballarc's skill tree): two clouds and two fields of stars, each a
    tiling `Texture` on a part behind the globe, and 26 glints. Each slides by its own share of the globe's turn and of the pointer (0.006
    to 0.15, each step nearer 2.5 to 3 times the one behind), gliding after the globe (`FOLLOW_RATE`), drifts, and swells on one loose
    spring: out of the dark and at CREATE, never at a pick. Round 1 had 0.34 rigid on the globe: 385 px a second, read as one fast layer. The clouds take the difficulty's colour. No
    layer comes nearer than `NEAREST`, or it is drawn in front of the globe.
  - **`Turn` is the maths** (the globe's spring, a hand's drag and fling, where each badge stands, two never closer than a thumb), in the
    page's px with no engine objects: the story and the film use it as the game does. `lune run tools/lune/missionmap.luau "$PWD"`
    after changing it or where a mission stands.
  - **The light** is one layer a difficulty (`ReplicatedStorage.Models.MissionLight`, saved with the Lobby place: 1,024 x 512 pictures with an
    emissive mask, made by `Assets/ui/missionmap/art/game_art.py`); one is drawn at rest, two while they cross.
  - **The screen** (`LobbyController/Party`): `Pins` (the badges, the votes and the lock, in a ScreenGui of its own whose empty part
    takes the hand), `Page` (the mission and its prizes), `Picks`, `Foot` (CREATE, or what the mission asks), `Seats` (heads and INVITE). `LobbyController/Picking` is every press, checked
    as the server will check it. The queue's card is `Party/Card`.
  - **Choosing with friends**: while the pad is `Choosing` only who is invited may join. The host's picks go up as they are made
    (`PickParty`, sent on by the pad's poll) and a friend's screen follows them; a friend's press is a vote (`VoteMission`, `PadMembers`),
    which decides nothing. A friend coming in starts the time over, `CHOOSE_MOST` in all. The host's own ladder opens a mission
    (`MissionsCore.LockOf`: the one before it finished, its goal and its boss, then its level or its Robux); whoever is invited comes whatever theirs. The host gone, the next member picks with time of their own.
  - **The countdown's two buttons** (`ChangeCountdown`, the host's alone): +15s once a party, which a party that fills then leaves alone;
    START NOW, shown while more than 3 s are left, launches the pods on the press.
  - **A mission not open yet** is on the planet under a padlock and can be put on the page; the foot says why it is shut: the mission to
    finish first (a press goes to it), the level, or the level beside UNLOCK NOW and its Robux.
  - **A mission bought** (2026-12-24, played in a Lobby playtest by probe, the purchase itself stood in for): `BuyMission` asks the
    server, which checks `MissionsCore.PriceFor`, gives the pad `PadsCore.BUY_SECONDS` under Roblox's dialog and opens it. The grant waits
    for the dialog to close (`LobbyService.GrantMission`; its worth in Gems if it opened meanwhile), then `MapRecords` goes out again and
    `Picking.Refresh` plays the unlock. `TProfile.Missions` keeps, by mission Name, `IsDone` (`MatchService`, as the goal is done; the boss killed is read off `DifficultyBest`), `IsBought`
    and `IsShown`: one open but not seen to open stays drawn shut until it plays on its page. `story done|buy|clear` tests it.
- **The sky** (`SkyController`, `Assets/models/Lobby/Sky`; 2026-12-16): a skybox stands at no distance, so the depth is in front of it. Far to
  near: the painted sky (`Lighting.DeepSpace`) turned 0.3 degrees a second by `SkyboxOrientation`; two shells of small stars and two of
  glints, a mesh each, that follow the camera only part of the way (`Follow`); a burning giant in a turning ring of stones in the window behind the first pads'
  pods and a moon broken open up the avenue, its pieces drifting, the same way (the light in both hearts breathes, in steps); asteroids really out there, drifting; a shooting star now and then. **What hangs in
  front of the shells is solid**: the halls' windows are Glass, and Roblox draws nothing see-through behind that. No SunRays and no
  Atmosphere (they washed it all grey): the sun's light on the map is `Brightness`, untouched. Asteroids follow the graphics level (`dealRocks`), and all of it
  stands still while the mission map has the view. `Client/Utils/shootingStar` is its shooting star and the map's.
- **Titles** (`GlobalShared.Core.TitlesCore`, the lobby's `TitlesService`, `TitlesController`, `TitleToastController`):
  words worn over the name on the head tags, after Survive a Million Monkeys' (the user's, 2026-12-13). Each one is a
  record in `TitlesCore.TITLES` (Id on the wire, never reused; Name saved), its goal and its look.
  - **Owned is worked out, never kept**: from what the profile already holds (kills summed over `Index`, the best
    `Records` wave, `BossFights`, `Events` completed, `Relics` found, ability levels, `Stats`, `InvitedFriends`,
    equipment, a bundle's `Entitlements`, the Robux in `Donations`), so a title added later is owned by everybody who already met it and a
    bundle's title comes with the bundle bought before it existed. `TProfile.Titles` keeps only the worn one, the ones
    the list has shown (NEW is owned and not seen) and the console's `Granted`.
  - **The donors' six** (2026-12-20, one a donation tier, goal `Donated`): Supporter, Big Fan, Patron, High Roller,
    Tycoon and Billionaire, in money green and gold climbing the rarities; the top two rain banknotes and coins that
    turn over as they fall (`TitleText`'s `Cash`: each one's width the cosine of its turn, darkening edge on). Owned
    by whoever gave before them; `tools/uimatt/Titles.story.luau`'s Donors films them.
  - `TitlesService` sends `Titles.Sync` (worn, owned, seen, each goal's count in `TITLES`' order) on load and on any
    profile change that moves one, and takes `Titles.Wear` (owned only) and `Titles.Seen`; `HeadTagService` adds the
    worn title's Id to `Profile.Public`. A match writes what titles read, and the next lobby sees it.
  - **One renderer, `GlobalClient/UI/TitleText`**: the look (`TitlesCore.TLook`: a font family, a flat colour or a
    ramp, a travelling ramp, a glow of stacked strokes, a light through the letters, letters that bob or stutter,
    particles), every motion a function of the caller's clock, so it moves only where somebody writes the clock: the
    head tag while near and drawn (`HeadTagController`, not on the Low tier), the locker while TITLES is up (only the
    rows in the window), the toast while it is up. A blackletter face is written in title case (`IsTitleCase`).
  - **An owner's and a YouTuber's mark** (the user, 2026-12-28: "should work the same as the vip"): the hammer and the red play button, by the
    player's role in group 34796361 (`NameMarksCore.OfRoles`: rank 254, Admin, and over is an owner; a role named YouTuber, whatever its
    rank). Each client asks Roblox for everybody's roles as they come in (`NameMarksController`, `GetRolesInGroupAsync`, public roles only:
    a hidden role shows nothing); no network event, no setting, nothing allowed by it. Drawn after the name on the head tag, before VIP; in
    the player list in the place of VIP's crown and a friend's busts (a donor's bill stands beside them, and in the place of the busts); and `[OWNER]` or `[YOUTUBER]` in chat (`VipController`). A role given
    while its player is in the server shows from their next join. **The YouTuber role's rank stays under 100**: from there up it is the
    console's moderator (`GlobalCommandsService`).
  - **Shown in three places**: the head tag (`HeadTagController/Tag`, the user's pick of four mock-ups,
    `Assets/ui/titles/preview/headtag-ideas.png` B: nothing behind it, the title on top, the class's shield (on no plate since
    2026-12-25, `Lettered.Picture`; its flash, light and echo are its white twin's), the name
    and VIP in one centred row, the level, the kills and the best wave under it, all lined in ink, from
    `Profile.Public`; a title put on
    stamps down lit white, one taken off fades, LEVEL UP drops over it), the cosmetics locker's TITLES section
    (`EquipmentController/Locker/Titles`: ALL | OWNED | LOCKED, a row each, owned first and each part by rarity, with
    the missions' segment bar; a row pressed wears it or takes it off, a locked one shakes, a bundle's shows its offer;
    the title on show stands over the stage copy's head in the dressing room, a BillboardGui on its Head), and the
    toast a title
    won comes in on (`TitleToastController`, in the surprise gift's place on the right, one card at a time, the best of
    what came together with +N MORE; WEAR wears it). A title is toasted once, ever (`Titles.Toasted`, written when
    its card is answered, runs out or is covered once it has landed; covered before that, it comes back), and what a profile owns as it first loads is neither
    NEW nor toasted (`TitlesService`): only a title won in play is news. The shop's cards list a bundle's title as a chip drawn as
    the head tag draws it (`ShopController/Parts.TitlePair`, on the shop's own title clock), EXCLUSIVE.
  - A row's Card has a fixed accent so its face is a baked picture (a Card whose colour is a source is drawn live).
  - Console: `titles give <title|all>`, `titles new`, `titles clear` (Commands.md). Stories: `tools/uimatt/Titles`,
    `TitlesLocker`, `TitleToast`, `HeadTag`.
- **The index** (`IndexController`, the lobby's `IndexService`): MONSTERS, BOSSES, EVENTS, POTIONS, RELICS and PASSIVES. A run's event
  (`Data/Events`, one record each, the Gold and Gem Zombies as events, not monsters) is met by everybody in the run as
  it starts or as they come in on it running (`EventsService.OnEventMet`), and completed by each player it pays as it
  ends in the run (`OnEventCompleted`: each event module's `Start(complete)` calls it, never when the run ended with
  it), both recorded by the Game place's `IndexService` in `TProfile.Events`, sent by `Index.EventsSync` and revealed
  like an enemy (`Index.EventsSeen`). A new event needs its record, a `meet` where it starts and its `complete`: the
  page deals it. Its picture is its own models rendered (`TEvent.Icon`, `Assets/ui/rendered/events/`; the models are
  `ReplicatedStorage.Models.Events`, Studio-owned in all three places: a changed model is copied from the Game place
  into the Lobby and AFK with `tools/studio_copy.py`); the treasure bodies have none and show their marks. A relic is
  found by a player each time a run gives them a copy (`RelicsService.OnFound`), recorded in `TProfile.Relics`, sent by
  `Index.RelicsSync`, revealed the same way (`Index.RelicsSeen`) and drawn as its model rendered (`TRelic.Icon`). An
  enemy is its rig rendered standing mid stride, over its silhouette (`TEnemy.IndexIcon`, `IndexSilhouette`;
  `IndexController/Picture.Still`): no picture on the Index is a ViewportFrame (UI.md, "No live model where a picture
  will do"). A passive (a run upgrade, `Data/Upgrades`) is found each time a run gives its player a card of it, picked
  at the pod or bought at the stall (`UpgradesService.OnFound`), recorded in `TProfile.Passives`, sent by
  `Index.PassivesSync` and revealed the same way (`Index.PassivesSeen`); the PASSIVES page is drawn by the relics' pieces,
  each passive a relic-shaped record whose Id is `Parts.PASSIVE_IDS` past its upgrade's (`Parts.RELICS_BY_ID`), so the
  two pages share the relics' state and only `init.luau` turns the ids back for the network.
  - **What is on each page is `IndexCore`'s** (global), for the screen, the claims, the titles and the achievements alike.
    **A page asks only for what can be met today**: a boss is on it once an enabled mission brings that very
    body (`TMission.Bosses`, or its map's in `MapsCore`), and what comes only in its fight (`TEnemy.ComesWith`: the Egg Sac, the
    Spiderling) with it. BOSSES is the T-Rex, the Spider Queen, the Red Queen, the Broken and the Crystal T-Rex.
    **The T-Rex is the tutorial's alone** (the user's, 2026-12-26; `IndexCore.IsTutorialOnly`, FOUND IN: TUTORIAL): it is played once, so a kill of
    another version of him finds him too, with no kill of his, for whoever missed it (`TutorialBossOf`).
    **MONSTERS and BOSSES stand in the order the game brings them** (the user's, 2026-12-25): the story's first mission each comes
    in (`MissionsCore.STORY`), then its `IntroRound` there; a mission moved or added reorders them by itself. FOUND IN is
    `IndexCore.MapsOf`: only maps a mission is played on.
  - **Each discovery pays once, by itself as its page comes up**, or with CLAIM ALL for the pages not on show
    (`Index.Claim`, a page, 0 for the whole index): the server works out what waits from the profile, writes
    `TProfile.IndexClaimed` ("Monsters:Mummy"), pays in one write and answers with what it paid, in the order asked.
    Nothing was migrated: what was found before waits for its page. `ESystems.IndexPrizes` switches it off live.
    `IndexController/Claims` asks, holds the Gems and XP back from the HUD and plays the answer; `Prize` is a card's part.
  - **A whole page's prize is its achievement's** (`TPage.Achievements`), paid by `AchievementsService` as it is finished and
    never claimed: MONSTER EXPERT, SEEN IT ALL, POTION MASTER, RELIC HUNTER, POWERED UP, and on BOSSES each boss's own
    (BUG SPRAY, BONE TO PICK, EXTINCT; the Red Queen has none, her fall counts for BUG SPRAY). CURATOR is the whole index (`IndexCore.WHOLE`).
  - **A page that grows takes nothing back**: a goal with `KeptBy` (`TitlesCore.TGoal`) stays met once that achievement is
    finished, so its title stays and it is never paid again; the new entry is one more to claim.
  - **The look for the whole index is the Collector Aura** (`Data/Cosmetics/CollectorAura`), CURATOR's `Cosmetic` in
    `AchievementsCore`: never sold, no colour slots. `GlobalClient/Utils/toyParade` is its host (the body, the seats free under
    what is worn, the wearers near by, low graphics), `Motion` its toys (`Hops` on the floor, `Flights` through the air, `Riding` on the body, `Ring` where one may
    land), `Seats`, `Kit`, `Toy` and `Types` beside it; `MatchController` says when
    a monster is left (`SetFight`) and the toys climb onto their player (VFX.md 118). Its instances
    (`Models.IndexAura`, `Effects.IndexFx`) go in the three places with `Assets/effects/index_aura/put_in_places.py`; a place
    without them draws nothing. The index shows it as the whole index's prize, under
    COMPLETION's bar.

#### The leaderboards

`LeaderboardService` (global), `LeaderboardController`, `LeaderboardsCore`. MOST KILLS, HIGHEST WAVE and TOP DONATORS, each ALL TIME,
WEEKLY and DAILY, one OrderedDataStore a board of a fixed name (Studio writes its own; the deletion templates match the
names), a week's or a day's figure stored past its period's floor (`LeaderboardsCore.Floor`: the period times 2^32), so
a new period reads only its own posts and overwrites an older one's; MOST KILLS is the most own kills in one run, never
a total.
- The Game place posts a run's kills as they land and the wave a player who started the run reached as it is saved
  (`MatchService`), written every minute, on leaving and on close; the lobby posts the all-time figures from the profile
  (the best run's kills and the best wave of its records) as it loads. The lobby reads one board every 15 s in turn
  (GetSortedAsync is 5 a minute and 2 a player) and sends it only when it changed.
- **A run with something bought in it with Robux counts on no board from then on** (2026-12-19, the user's call: the
  boards' reputation; `PurchasesService.HasSoldForRun`, the hardest achievements' own test, the whole squad's run):
  `AddKills` and `ReachWave` stop, and a record raised in it raises only the player's own bests, never the boards'
  figures read off it (`TRecord.BoardKills` / `BoardWave`, `LeaderboardsCore.HoldBoard` before every raise,
  `BoardBests`). What the run reached before the purchase stays posted. The player is told only after the run (the
  results' OFF THE LEADERBOARDS, `TMatchRecord.WasBought`) and on the boards' small print, never as they buy.
- **`unboard` keeps a player off for good** (`TProfile.IsOffBoards`, kept through a reset; `reboard` clears it): their
  loads post nothing.
- Drawn in the LEADERBOARDS room on its boards, title bands and plinths (Maps.md section 11, UI.md "the leaderboards").
- Each board's #1 of all time is a statue of their own avatar the server builds (`LeaderboardService/Statues`: R15 with
  its layered clothing, never the match's R6 body; built on a client it lost its clothes), posed by every client on its
  board's keyed loop in its board's aura (`LeaderboardController/Pose` and `Aura`, Animations.md 45, VFX.md 77) under
  its board's crown (`LeaderboardController/Crown`: `make_champion.py`'s crowns, uploaded as equipment,
  `Models.Equipment.ChampionCrown<Kills|Wave|Both>`). **A player #1 of all time on both play boards is shown on both
  side statues** (the user's, 2026-12-19, when the room's middle went to the #1 donor): each client dresses them in the
  grand look (`Statue.SetLook`: the purple crown and aura, the nonchalant loop, `#1 ON BOTH` and both numbers on the
  plaque, the plinth's neon violet) and brings them into it with the grand landing's rings and flare. The server stands
  no third statue.
- **A board's #1 wears its crown and its aura** (a head cosmetic and an aura cosmetic with `TCosmetic.Leaderboard`: the
  red Kills Crown and Kills Aura for any MOST KILLS board, the blue Wave ones for any HIGHEST WAVE one, the purple Grand
  ones for one of each at once). The lobby gives both as it reads them #1 (`EquipmentService.HoldCosmetic`, never put on:
  the receipt's EQUIP does it, and one lost and won back stays off; the crown's receipt played by `ShopController` off `Leaderboards.Crowned`) and takes both back, the slot's
  look left empty, once its boards say otherwise and `LeaderboardsCore.CROWN_HOLD_SECONDS` (a day) have passed since a
  lobby last saw them #1 (`TEquipmentSave.CosmeticsHeldUntil`). A champion's aura is drawn by
  `GlobalClient/Utils/championAura` in both places (fed by `EquipmentWearController`; the kit `Effects.LeaderboardFx` is
  in every place). Console: `crown kills|wave|both|donations|clear`.
- **TOP DONATORS** (`DonationsCore`): Robux given for nothing in the game but the place on the board and, for its #1 of
  all time, the week and the day (`LeaderboardsCore.CROWNED_PERIODS`, as the play boards' since 2026-12-20), the Money Aura (`TCosmetic.Leaderboard` "Donations", an aura
  with no crown, its receipt off `Crowned` all the same). Six tiers, each a developer product (`EProducts.Donate<n>`,
  `tools/shop/create_donations.py`), granted by `LeaderboardService` into `TProfile.Donations` (all of it, and the
  week's and the day's by `OrdersCore.Period`) in the receipt's one write, kept through `resetdata`; the boards are
  posted from those figures, each keeping the most, so a receipt sent again never counts twice. A lobby that grants one
  puts the donor's rows right on its own boards at once (`LeaderboardService/Rows`), keeps that figure over the reads
  until the store has it (`DONATION_HOLD_SECONDS`), and tells everybody (`Leaderboards.Donated`): every client near
  rains the Money Aura's money over the board and fountains it off the donor's plinth (`LeaderboardController/Show`),
  the rest are told who gave what in a toast, and the donor's card is struck and their receipt plays
  (`ShopController.Thank`, `Receipts.Donation`). The donate screen (`LeaderboardController/Donate`, a lobby screen by
  `LobbyController.AddScreen`) opens from the board's DONATE and the prompt at the donor's plinth; `ESystems.Donations`
  switches it off live. Console (Studio only): `donate <robux>`. Headless: `tools/lune/leaderboards.luau`.
- **A donor wears their tier's bill** (2026-12-20): `LeaderboardService` tells everybody each donor in the server and the
  tier reached (`Leaderboards.Donors`, as anyone's changes and to each player as they join), `DonorsController` (global)
  holds it, the lobby's head tag draws the tier's picture after VIP (`HeadTagController/Tag`, lettered as the figures'
  marks, grown in on a first donation, punched with a ring as it climbs), and chat puts a banknote emoji before the name
  (`VipController`, which owns the chat's one callback: chat draws no pictures). The tiers' pictures are banknotes
  climbing to a hoard (`DonateBill` to `DonateHoard`), on the donate screen, the board's sign and DONATE, the prompt and
  the receipts.
- **Every donor wears the Donor Shades** (2026-12-20; `Data/Cosmetics/DonorShades`, `TCosmetic.IsDonor`, a Head look worn
  over the avatar's own hats and hair): one pair for every donor, never a colour a tier. `LeaderboardService`'s
  `giveShades` puts them in with a donation's grant, in the receipt's one write (`EquipmentService.GiveCosmetic`: worn
  when a head slot is free), and gives them to an earlier donor as they load (`DonationsCore.IsDonor`); switched off,
  they wait for a load once the switch is back on. The first donation's receipt lists them, and a tier newly reached
  lists its title (`Receipts.Donation`). The #1 donor's statue wears them (`LeaderboardController/Shades`): welded to
  its R15 head, placed from its FaceFrontAttachment as an R6 head's hat sits from its face, drawn in the statue's
  folder; they come down onto its face as it lands and slide down its nose at each flare of its aura (only the
  Weld's C0 moves). Headless: `tools/lune/leaderboards.luau` (once over two donations, on load, never twice).
- **The donate screen shows what a donation gives** (2026-12-20): each pillar's name is the title its tier gives
  (`TitlesCore`, goal Donated at its Robux, drawn by `TitleText` in its own look; the tiers' `Name`s are those
  titles), a check on every tier reached, and under the staircase the player's own head tag (`HeadTagController/Tag`,
  their `Public` figures) wearing the title and bill of the tier under the hand or the next one up, the Donor Shades
  card and the Money Aura's (#1 DONOR ONLY, or YOURS).

#### The range

**The range's dummies are the match's monsters** (2026-12-04, the user: a grab "works bad, probably because those
zombies are not really skinned meshes"; the mummies since 2026-12-14): each is drawn as its stand-in monster's skinned
rig (`RangeController/Rigs`: `RangeCore.TDummy.Enemy`, the Mummy in a look each client picks at random as it makes
its dummies, the tough one the Stone Colossus, `TOUGH_STAND_IN`; Idle while the range is drawn, its Attack for a
biter's swing). **Root is written again at PreSimulation** (`Rigs.Hold`): the Animator runs after PreRender, and a
set that keys Root (the mummies' do, at weight 0) puts it back at rest, which drew every dummy at the origin. Each on the
place's `Stand` (all a `Range.Targets` model holds: the old part zombies were taken out on 2026-12-07, as raycasts at
the lobby took their green for debris), shot by the stand-in's own shape. A kill ragdolls with a match corpse's numbers
(`GlobalClient/Utils/ragdoll`), the dummy dropping back onto its stand as a match zombie arrives.

- A trick that works on bodies is tried there as it plays in a match.
- The dummies have the stand-in's health (`RangeCore.HEALTH`, 33): every gun past tier 1 kills one a shot, so anything
  that builds over several hits (a chill to frozen through, a shock to its strike) never shows there; judge those in a
  film on the data's numbers or in a match.
- The rigs face their own +Z (as `EnemiesController`'s `buildTarget` has it) and their Idle keys Root: placed by their
  feet's frame, turned half round, and a fall starts from the frame last placed, never Root's Transform.

#### The SHOP's theatre

`TheatreController`, Maps.md section 14. The SHOP room is a glass case where a featured offer this player does not own
plays its scene in the world, with the game's own effects, sounds and zombies, all coming in through hatches in its
ceiling (a class bundle's through the shop card's own scene code, `Show.InWorld` on a scene of its own for the case
that ends as the card's does; the Shark Launcher's `TheatreController/SharkShow`).

- Its three surfaces (`TheatreController/Screens`: the marquee and the back wall's niche on the offer's own card face,
  and the hologram on the glass) switch, buy and turn the sound on, which is off until asked: every theatre sound goes
  through its `isHeard`, the shark's through `SharkShow.SetHeard`.
- The glass frosts between shows; a show runs only while the camera is near (nothing of it runs while a screen's show
  room has the camera), and what it throws (bricks, corpses) stays behind the glass (`thrownPieces.Rooms`, `Zombies`'
  `TKit.Room`), its bricks landing silent while the sound is off (`thrownPieces.TRoom.IsHushed`).
- A beat's effects-module callback is routed by its negative caster id (`Show/Routes`) and never reaches the lobby
  kinds' own handlers (their sounds and shakes).
- **A show never writes the place's Lighting** (a tint or a dim is the whole lobby's, not the case's): a module that has
  one is told to leave it (`rideFx.Mount`'s `isNightless`, `doomsdayFx.Call`'s `isGradeless`, `axeFx.Slam`'s `IsOwn`
  false).

#### The offer card

**A gun or class Gems do not buy opens its offer card** (`ShopController.ShowOffer` / `ShowPlus`,
`ShopController/Popup`: the shop's own card for its bundle, or the Plus card of a gun Roblox Plus members claim free,
`TGun.IsPlus`), over the screen up, with its price under it and EXIT going back one step: UI.md, "The offer card". Plus
membership is `Player.HasRobloxSubscription` (ShopService, `Shop.Plus`), never `MembershipType`.

#### ORDERS

The daily and weekly orders (`OrdersCore`; UI.md, "Kill All The Monsters: ORDERS"; the screen's third tab is the achievements',
below) have no button: **looking at a tab gets what waits on it** (the user, 2026-12-26: "the player should not have the
gems before getting them from the orders / achievements").

- **An order finishes in a match** (`OrderProgressService`; the match's notice stamps it, `HudController/OrderToast`) and its
  `Prizes` go into `TProfile.Waiting`, the amounts of that day, in the same write (`GlobalServer/Utils/waitingPrizes`).
  Until its board is looked at nobody has them: not the counter, the level, LEVEL REWARDS, the PLAYERS list, a
  leaderboard nor what can be spent.
- **The look** (`Orders.Seen`, `Achievements.Seen`: sent as a tab comes on show) names only the tab. The server takes what
  waits there off the list and pays it (`prizes.Grant`) in one write, with its source for the analytics
  (`waitingPrizes.Redeem`), so a crash, a leave or a second look neither loses nor doubles it. What waits outlives its
  board: a daily order not got comes on the next day's board as "1 EARLIER ORDER PAID" (the wire's Ids past the fifth).
- **"Seen" on the wire is "got"**: a finished one is told unseen exactly while its prizes wait, so the "!", the replay and the
  payment never disagree, and one paid before there was a wait (a save from before 2026-12-27) is not played or paid.
- The screen (`OrdersController`) replays each board from what its player last saw (`TOrderBoard.Seen`): bars fill with a tick that climbs (`tickFills`), orders
  finished since are stamped (`UI/Stamp`, the daily rewards' CLAIMED too) and their Gems and XP fly into the counter and the
  level plate (`Client/Utils/prizeFlights`, the boards' and the achievements' alike), held back from the HUD only while they
  fly (`Client/Utils/heldPrizes`: each prize asked for is an entry of
  its own, so a new day, a screen shut between a card's Gems and its XP or a second look never holds back again what had
  landed).
- Switched off (`ESystems.Orders`), nothing is paid and the client shows nothing waiting; the server goes on saying what
  waits, so no look is taken for paid, and it is there once they are back on.
- `tools/lune/waiting.sh` plays all of it (leaves, lost servers, a save that takes no writes, new days, looks sent by hand).

 A list of prizes on screen is `UI/PrizeParts`, a count toward a goal `UI/SegmentBar`.

#### Achievements and badges (2026-12-16; the weapons they give played in Studio 2027-01-01)

Sixty-six goals (seventy-one where the waves past 20 are on) finished once and for good, the third tab of ORDERS, each with a Roblox badge (`AchievementsCore.LIST`;
UI.md, "Kill All The Monsters: ACHIEVEMENTS"; Balance.md section 17).

- **Goals are the titles'** (`TitlesCore.TGoal`, counted by `TitlesCore.ProgressOf` for both): worked out from what the
  profile keeps, so one added later is finished at once by whoever already met it. **An achievement that is also a
  title's goal names the title** (`GivesTitle`) and reads its goal and target from there, so the two never differ and
  the title is shown as one of its prizes; every other achievement is a first or a feat no title asks for
  (`tools/lune/achievements.luau` fails on a goal written twice). No goal counts levels (the AFK world pays XP) or asks
  for a purchase.
- **Nine give a weapon** (`TGun.Achievement` names the achievement, `AchievementsCore.GunOf` reads it back; Balance.md section 17). It is theirs at the look
  at the tab, as every prize is (`waitingPrizes.Redeem` says a weapon was among them, and `AchievementsBoardService` then sends `Loadout.Sync`). Once the look's moments
  have played, `AchievementsController` reveals each weapon they had not (`weaponReveal`) over EQUIP or AWESOME!. On the weapons screen its card says WIN, and
  its slab, ACHIEVEMENT, opens the tab on that one (`WeaponsController.AchievementAsked`, `OrdersController.Open(name)`), and comes back to the gun.
- **FINAL BOSS** (2027-01-01, not played) asks for wave 100's boss in every mission that has him, on every difficulty: `MissionsCore.FINALS` and `FinalsOf`, one feat each, counted by `FeatsService`'s
  `countFinal`. Its card has a grid in place of its bar (`AchievementsController/Finals`), told by `Achievements.State`'s last list. It, the four giants' and their titles are listed nowhere while `MapsCore.HasDeep()` is false (`TitlesCore.DEEP_ONLY`).
- **One place decides, in either place**: `AchievementsService` (global) reads a player's goals again half a second after
  their profile changes; a met one is written down (`TProfile.Achievements`, the time), its prizes kept in
  the same write for the tab's next look (`waitingPrizes`, ORDERS above), told (`Achievements.Completed`) and its badge given. The lobby's `AchievementsBoardService` sends
  the tab its counts (`Achievements.State`) and keeps what it has shown (`AchievementsSeen`).
- **What only a run knows** is `FeatsService`'s (Game place): `Count` and `Reach` into `TProfile.Feats` (`EFeats`): the
  last one standing clearing a wave, a boss with four in the run, the longest streak with no blow landed (one blow adds
  20 at most, so a bought nuke is no streak), the Hot Potato in hand, going down to a boss, the Boulder's and the
  Crusher's monsters, the best wave a difficulty (`DifficultyBest` is also written by runs with commands), missions done and pods ridden home
  (`MissionsService`, `MatchService`), the Drill guarded with no breakdown, waves cleared alone on the Pistol, and a first
  boss killed fast on Hard or harder (`FAST_BOSS_SECONDS`), missions done and pods ridden home
  (`MissionsService`, `MatchService`), the Drill guarded with no breakdown, the waves cleared alone on the Pistol, and a
  first boss killed fast on Hard or harder (`FAST_BOSS_SECONDS`).
- **The hardest count only in a run nothing was bought for** (`PurchasesService.HasSoldForRun`: any run product given to
  anybody in it, until PLAY AGAIN), and their cards say so: alone is a run nobody else was ever in, one who left again
  counted; unhit is no blow landed since wave 1, or while a boss was up. HELL AND BACK and the rest take any run. 100% asks
  for every other one, so one added later is asked of whoever has not finished it yet (its title's `Target` is their
  number, checked as `AchievementsCore` loads; whoever finished it keeps the title). Each of the six gives a title.
- **A console command finishes none**: while its runner is marked (`runCheats.IsMarked`), or in a match while anybody has
  used one in the run (`runCheats.IsRunTouched`: a wave skipped is skipped for the squad), nothing is judged, and what
  the counts gain is kept in `TProfile.Cheated` and taken off for good (`AchievementsCore.SetAside`, `Clean`), as kills
  and bosses of such a run are written all the same. A best wave such a run reached counts once a wave past it is
  reached. `achievements finish` (Commands.md) marks one 0: its prizes wait too, no badge, and the real
  thing still comes. What a command gave and is spent later (Gems on a weapon after rejoining) is not caught.
- **Badges**: `BadgesService` gives one as its achievement is finished, asks again after 5, 30 and 120 s when Roblox will
  not, and in the lobby gives every one the profile earned and Roblox does not show (one `GetUserBadgesAsync` list a
  visit, a second between two), every wait with a share of chance in it. **How rare one is** (`Achievements.Shares`, the
  card's "RARE 4.2%", the stage's "4.2% OF PLAYERS HAVE IT") is each badge's `AwardCount` over the most given one's, read
  by each lobby server about once an hour and shown from 100 players on; Roblox's own `Rarity` is one day's visitors
  given it that day, which falls to nothing. The day one was earned is the profile's, no call. `EBadges` holds the ids; 0 is one not made yet, passed over. None in Studio. They are made by `tools/badges`
  (its README), never without the user's yes. **Roblox's own badge notice is off**
  (`BadgesNotificationsActive`, `DefaultRobloxUI.client`): it came up over the abilities, in a boss's scene too.
- Switched off with the orders (`ESystems.Orders`): nothing is finished meanwhile, and all that was met is once it is
  back on.
- **Adding one**: an entry at its rarity's place in `LIST` with a new Id, then `lune run tools/lune/achievements.luau
  "$PWD"`, `Assets/ui/achievements/badges/build.py`, `tools/badges/catalog.py`, and the badge with the user's yes.

#### The free rewards

`FreeRewardsCore`, `FreeRewardsService`, `FreeRewardsController`. Like, favorite, notifications and the group each pay
Gems once, and all four the SCAR, which no other way gives (`TGun.IsFreeReward`: its weapons slab reads FREE REWARD
and opens the screen).

- Roblox lets a server check the group (from a fresh list of groups: `IsInGroupAsync` keeps its first answer) and the
  notifications (Open Cloud's `notification-opt-in`, with the experience secret `NOTIFY_READ_KEY`, scope
  `user.user-notification:read`, and HTTP requests allowed). On = paid at once. Off or no answer (no key, HTTP off, an
  outage) = asked for (`FreeRewardsCore.ASKED_KEYS`) and paid in a later visit, so under-13s, who get no prompt, still
  reach the SCAR. `CanPromptOptInAsync` is never proof: it is also false for 30 days after the prompt was closed. The like is done as other games do it: its first press is written down (`ASKED_KEYS` too)
  and its claim opens only in a later visit (leave, like, come back); nothing documented lets a game check one (looked up
  2026-12-30). The favorite is Roblox's own prompt answering on the client: no server check either.
- Opened by the plaza's gift (`Workspace.Lobby.Map.Extra.FreeRewards`, a pressed prompt, built by
  `tools/lobby/free_rewards_pad.luau` in the lobby and the AFK place) through `swapTo`. The gift is
  `Assets/models/Lobby/FreeRewards/Gift.bbmodel` (`make_gift.py`; `export.py`, `to_fbx.py`, `upload.py` beside it, the
  Witch's chain), a MeshPart a piece: the controller turns and bobs it and, while the screen is up, opens it in the
  generator's `OPEN` pose (a Blockbench turn is about X first). Story: `tools/uimatt/FreeRewards.story.luau`, renders
  `Assets/ui/freerewards/preview/`.

#### The black market (2026-12-15: the walk in, the way out and the call from the weapons screen played in a Lobby playtest and read by probes; the buys probed before the cave moved)

`ShardsCore` (global) holds what things cost in shards and takes them: the market's prices and the last two levels of every
weapon and ability (`LoadoutCore.UpgradeShards`, `AbilitiesCore.UpgradeShards`; `LoadoutService` and `ClassesService` take
them in the level's own write, and `MutationService` sends what is left as the profile changes).

**A shard is its type's model and its type's picture** (2026-12-20; Models.md 123): eight models (`ReplicatedStorage.
Models.Shards.<Name>`, the seven types and the T-Rex's of the tutorial, Studio-owned in the Game place, put by
`Assets/models/Shards/put_shards.py`) and the pictures rendered from them (`TShard.Icon`, `EIcons.Shard<Name>`). **A
type's shard is drawn by its own picture, never `EIcons.Shard` tinted with `TShard.Color`**: the cost cells
(`UI/ShardParts`), the flight into a level's star (`UI/ShardFlight`, `GemFlight`'s `PictureOf`), the market's cost rows,
the lab's refund flight and the match's chip. The white `EIcons.Shard` is left for what names shards in general (the
STOCK tab, headers, the admin panel, the Siege's souls). A kill's shard (`Mutation.EnergyDropped`, to its killer, and now and then to a teammate near; a
boss's to everybody; two events a drop with DOUBLE SHARDS, `ShopCore.ShardsPerDrop`) is flown in the world by `Client/Utils/shardDrops` (VFX.md 112), which the match's
`MutationController` throws and whose landings it counts on its chip; `greenShard` is the T-Rex's model.

`BlackMarketCore` (global: the pool, the weapons sold only here and their Robux prices, the six of each half hour worked out from the clock, a restock's roll, the odds,
each weapon's shard price), the lobby's `BlackMarketService`, `BlackMarketController` and `LairCore`, and the Game
place's own small `BlackMarketService`. PlanBlackMarket.md is the design, its section 12 the visit.

- **A visit is taken, choose, out, and nothing of it waits on the server** (the user's, 2026-12-15: the plaza snatch
  and the wind-ups were too long). **In**: the body walks into the mist (its sheet stops a body only before its profile
  has loaded); the frame its root is `LairCore.IsPastMist` its own client anchors it, draws the copy on her thread
  (her Snatch from its start) and dives the camera in after it, then tells the server `Enter`. The server believes a
  body whose copy of it (behind its client) is `LairCore.IsAtDoor` (in the door's width up to 8 studs out, or inside),
  anchors it, puts it behind the mist (`LairCore.PARK`) at once and tells everybody `Grab` (0: walked in); refused, it
  tells that player `Let` 0 and the client gives the body back (or after `CONFIRM_WAIT`). Its 0.1 s look at the cave
  only takes a body inside that never said so (a teleport, a respawn). **Called**: a market weapon's slab on the
  weapons screen (`BlackMarketController.Summon`) shuts the screens and rolls her mist over the screen
  (`BlackMarketController/Veil`); once it covers, `Visit` asks the server, which streams the cave round `PARK`
  (`RequestStreamAroundAsync`) and takes the body from wherever it stood (`Grab` 1; everybody else sees a burst of silk
  where it stood). The copy is caught already flying (`Timing.CALLED_FROM`), the camera opens just inside the door
  (`LairCore.CALLED_EYE`) as the mist blows apart, and the screen opens on that weapon (its cocoon, or its ALL card).
  Where she cannot take them (the AFK world, a pad, no profile, no answer in `SUMMON_WAIT`) the slab opens the ALL page
  where they stand. **Out**: EXIT, B or a jump begins the way out on the client at once and tells the server `Leave`
  (taken from `LEAVE_AFTER`); she throws (or sends down her line, anything bought that visit) from just before her
  throw (`Timing.FLING`/`SLIDE`'s `From`, blended in from her Hold over `SEND_BLEND`; the slide at 1.2x), the camera
  backs out through the mist ahead of the body, and the server sets the real body down as the copy lands and frees it
  as it gets up. The line out is pinned on the plaza and bent through the hands (`Visit`'s `drawLine`); the get-up
  brings the copy's joints to rest by hand (`Body.Stand`, `Body.Rise`: a clip stopped leaves its joints where they
  were, so a blend from it lands nowhere); the weapon it came out with is put away into it (`Body.Stow`) before the
  real body takes its place. **A held body found moved is let
  go at once** (`Let` 0): a party's pod or a console teleport has it, and is left to hold it.
- **Every client draws a copy** (`BlackMarketController/Visit` the stages and the one uncut camera,
  `BlackMarketController/Body` the copy). This player's own is carried on her rig's `Victim` bone, its limbs on the clip
  of the same name (`Animations.MarketHeld`, hers in `Enemies.SpiderMarketHeld`), so a blend of her grip blends it too;
  its RootJoint is never blended. **Her catch is a cut** (`Lair.Catch`, from any time into the Snatch): blended from her
  Hold, her bone carried the body out to the door and back. Anybody else's is drawn on the plaza only, its way out read
  from `HeldPaths` (GENERATED by `held_clips.py paths`, as the camera's way out is; the way in is `Visit`'s own dive,
  from wherever the player's camera stood). The plaza's clips (`Meet`, `Shrug`, `Open`, `Hop`) are still uploaded and
  no longer played.
- **The shop's shot answers her shows** (`BlackMarketController/Lens`, laid over `Visit.View` while she holds the player,
  on springs, so nothing it looks at jumps): a little turn, step aside and push toward the cocoon the hand is on (5
  degrees for the outer ones, 2 for the middle: the cards under them stay where they are); a sale's look up with the
  cocoon she hauls, creeping in toward the cut, a knock out at the cut and a dip at the catch (by the weapon's
  `Cocoon.Grade`), then down with the weapon into the hands and back as the cards return; a restock's look up into
  the roof. `Lair.Show` is the show running, `Lair.Subject` what it follows.
- **`Lair` counts in cocoons, its callers in stock slots**: `SetStock`, `Pick`, `Sell` and `Stir` take a slot and hang
  a short stock in the middle cocoons (`Offset`); `Show.Index`, `Picked` and the clips' names (`Offer3`, `Sale3`) are
  cocoons.
- **A cocoon's weapon is turned by its icon's frame** (`Cocoon`'s `poseOf`: `GunPicture.OfGun`, the frame its render
  was drawn from), never by its Handle: a book's Handle is its hinge with its cover on -Z. **A restock's new six wait
  for their deal** (`nextStock`, dealt at `Timing.SPIN - 0.9`) while the old cards leave from `LeftAt`; nothing is
  bought from the old ones meanwhile. The market's cues and the held body's clips are warmed with the lobby
  (`warmAssets`' `Lobby` place).
- **Her rig is stood by its Root, not by its mesh's middle**, which is 1.45 studs behind it: stood by the mesh, she held
  everything that far off the marks her clips are made to.
- **The stock is never sent.** Every side works out `BlackMarketCore.Stock(window)` from
  `Workspace:GetServerTimeNow()`; `BlackMarket.Sync` carries only what the clock cannot say: the console's window
  offset, a restock of the player's own (`TProfile.BlackMarket`: its half hour and its weapons' Names) and whether a
  restock is offered them (the product on sale, `ShopService.IsRandomRestricted` false, the pool not all owned). It is
  sent on load, on a profile change that moves it, and to everybody as a half hour turns.
- **The server** takes `Buy` (guards inside the write: priced here, not owned, in this player's stock now or within
  `BUY_GRACE_SECONDS` of the turn, the shards held; the gun goes straight into its tier, as a Gems buy does, and
  `LoadoutService.Sync` and `RangeService.LoadoutChanged` follow), answers every one with `Bought` (0 refused) and
  tells everybody `Sold`. The restock is `PurchasesService`'s
  (`EProducts.MarketRestock`), granted once Roblox's purchase dialog has closed, so she never spins it under it.
- **The cave is two halves.** The place holds what stands still (`Workspace.Lobby.BlackMarket`: Maps.md section
  17). Each client draws what moves at `LairCore`'s places, only while its own body is near the cave
  (`LairCore.IsNear`): the Queen (`BlackMarketController/Lair`: her match rig on her dais, her Root left where her clips
  key it, so nothing writes it each frame; her clips are **made to `LairCore`'s places and `Cocoon` and `Timing`'s
  numbers: change them together**, `Assets/models/Bosses/Spider/anim/held_clips.py`), six cocoons
  (`BlackMarketController/Cocoon`: the net is ONE mesh, `Models.Cocoon`, welded with its cap and bead to one anchored
  shell; the weapon inside a `backGunModel` on its Handle, a line to the roof, a light in its rarity under the soft-glow
  cap), their shows on `Timing`'s clock (a sale, a restock, a pick), and the mist in the door
  (`BlackMarketController/Mist`: a black sheet behind puffs of fog, loose parts; `Visit.IsMistOpen` says when this
  player goes through it, and it is blown apart for that client alone). **The sheet alone hangs at any distance**
  (made by `Mist.New`, from the start): the fog goes with `IsNear` and the engine thins it by distance and graphics level.
- **What the lair costs** (measured 2026-12-15 on a PC): 130 loose threads a cocoon were 850 parts moved every frame; as
  one mesh each it is 70 parts, 3 ms to build (15 before), 0.04 ms of script a frame (0.07 to 0.10). **Behind the shut mist
  nothing is stepped** (`Lair.Step`'s `isSeen`, `Mist.IsShut`): the cocoons hang still, her idle stands at speed 0, and no
  restock or sale is played or heard, since nobody can see one. The mesh is made by `tools/lobby/cocoon_net.py`; after
  `model` run its `push` and save the place, as Rojo's live sync cannot write a mesh's id and leaves the part blank.
- **The screen comes by itself** once she has the player (`Timing.SCREEN_AT` into the Snatch, a beat after her grab), asked for again while
  another screen the player opened is up. The body cannot walk, so the pad's selection goes to the cards at once, and A
  and D or the arrows walk them.
- **The screen** (`BlackMarketController/Screen`, UI.md) joins `LobbyController`'s `isPlayerScreenUp`, `closeScreens`
  and cover; it is asked for through `BlackMarketController.Asked` and opens only in her legs. It reads the shards
  from `MutationController.Energy()` and the guns held from `WeaponsController.Levels()` (a Blink event has one
  listener: a second `Sync.On` would take the first's place).
- **Players read WEB OF FORTUNE** (2026-12-15); the code, the console and the docs say black market.
- **The ALL page** (`BlackMarketController/All`): every weapon sold only here, for Robux in stock or not. In the cave it
  is the second tab; **a market weapon's slab on the weapons screen calls the player into her legs** (above), and opens
  it alone only where she cannot take them (`WeaponsController.MarketAsked` -> `OpenAll`, its EXIT back to the weapons
  screen). The cocoons are only sold in the
  cave. Each weapon is a product granted by `BlackMarketService` (after Roblox's dialog shuts); one already owned by then
  is paid back as Gems.
- **The first brew is taught** (2026-12-26): whoever has never brewed is walked through one by GOOBER as they press LAB
  (`MutationController.Visit`, `MutationController/Guide`: `Gift` the shards he throws; him, the layers and the lit button are
  `Utils/gooberLesson`'s; the bench's `Open` never is, `BenchGuide` is it for the bench). What it draws for a moment is let go the
  moment it is over (`show`). `MutationService` gives the shards of
  `PotionsCore.FIRST` once, whatever a client sends, and the first potion brewed out of them is always that Epic one.
  `TMutation.Guide` is `Given` or `Done`; `PotionsCore.GuideOf` says what is owed, and it is not offered with no brew left
  today, with the potion switched off, or with the given shards spent on something else. After a change:
  `tools/lune/brewguide.luau`. To see it again: `potions clear`. The visit log says when it was given, done or skipped,
  each brew, and the first potion equipped.
- **Shards are types** (`Data/Shards`, `PotionsCore.SHARDS`; 2026-12-15): an enemy says which it drops and how often
  (`TEnemy.Shard`), saved by type Name in `TMutation.Energy`, sent by EShardsIds. A type's lab card opens once one enemy
  that drops it is in the player's Index (`PotionsCore.IsShardMet`), and the Index tags each enemy with its type.
- **In a match** the Game place's `BlackMarketService` tells each player, as a half hour turns, the rarest Legendary
  or Mythic they do not own in the new stock (`BlackMarket.Stocked`); `HudController` holds it while a boss or an
  execution is up and tells it on the toast under the crosshair (`toasts.Market`, `Toast`'s "Market" kind).
- **`LobbyController` freed a local for it** (the pad-hold constants are one `HOLD` table): a number constant costs
  no register at -O2, a table does, so folding two numbers into a table made the count worse.
- Console: `market`, `market restock`, `market window <offset>`, `market clear`. Headless:
  `tools/lune/blackmarket.luau`, and `tools/lune/lair.luau` for which clip of hers plays when. Story: `tools/uimatt/BlackMarket.story.luau`, the toast `Hud.story`'s `Market`.

#### The drop bays (DropBayController, 2026-12-14 round 2: launched in the AFK place by probe, the lobby's rendered in ror from the plan)

Each pad's ship is gone (kept in `ServerStorage.Retired.Spaceships`, Lobby and AFK). Behind each pad stands a bay
BUILT INTO THE PLACE (`Workspace.Lobby.DropBays.<Pad>`, Persistent, made by `tools/lobby/drop_bays.py`, Maps.md 15):
under each of its four pods (`PadsCore.PODS`, a straight row 21 studs behind the pad's middle) a real hole through the
hall's floor with a chute under it, two leaves that swing down (`Hatch<n>.LeafLeft` / `LeafRight`), a green rim, and
the pod itself (`Pod<n>`, a copy of the model, shut, legs folded) standing on the leaves. Nothing holds a pod from
above (a gantry with jaws was sent back). `Workspace.Planet` (`Assets/models/Lobby/Planet`) hangs 1,684 studs under
the floor, its `Clouds` shell turned by the client.

- **The place's pods are stand-ins** for Studio and the server: `DropBayController/Bay` takes each out on the client
  and `dropPodRig` draws its own in the same frame, so the rig's code is the run's.
- **A member's root is anchored in its pod's seat** (`PadsCore.SeatAt`) and the server plays its pose on its Animator
  (`LobbyService`'s `sit`: their place's, `PadsCore.POSES`, the same the black body waiting there had). The clip carries the body
  (a pose in the doorway is still a root in the seat), so `PadsCore.IsInParty` (the pad or its bay) is what "still
  on the pad" means on both sides, and `Shot` reads the seats.
- **An open place's black body sits in its pod too** (`Party/Ghosts`): an R6 rig of Motor6Ds on an
  AnimationController, its root at the seat, playing a pose by its place. **Its track is loaded once the rig is in the
  world**: loaded on a rig outside it, the first Play moved nothing.
- **A pod says what it is**: open with its lamp on for a place the party offers, the member's name on its plate, its
  walls green once taken, its ring of lights the pad's countdown.
- **The launch** (`EPhase.Teleporting`): the server plays Seat (or the pose's own Out), Launch and Ride, waits
  `PadsCore.LAUNCH_SECONDS`, then teleports. Each client shuts the taken pods, charges them (walls beating faster,
  lights running up, bells warming, the pod shaking), swings the leaves open on a spring with steam rolled out along the floor
  and drops the pods on their fire (`DropBayController/Launch`, in the house fire: VFX.md 101),
  **moving each member's root with its pod on its own screen** (the server holds it in the seat; a
  client's write to an anchored part stays local). A rider's camera pushes in, cuts under the station, lets
  the pods go past and turns down with them toward their mission's place, which `DropBayController/Target` has turned under them
  and lit on this client, into white until the teleport (kept close behind the pods it looked level and never saw the
  planet). A party that could not leave is back in its bay as the
  pad opens again, the leaves shutting under it.
- **The AFK world's map is rebuilt whole by `tools/afk/build.py`**: after one, run `drop_bays.py plan <dump> <out>
  --afk` and `push <out> afk` again (its hall is not stretched, its bays stand side by side), and `put_planet.py`.

- **WELCOME BACK** (`ComebackCore`, `ComebackService`, `ComebackController`; 2026-12-22): who comes back after 3 UTC days
  or more is owed 500 Gems, 2 spins and a brew, once in 14 days counted from the last one taken, until they take it.
  `TProfile.Comeback` keeps the last day they were seen in the lobby (or the AFK world), apart from the daily claim. The
  service works it out in the write that notes the day, and tells the screen what it would pay now (spins and a brew as
  Gems where paid random items are restricted, once PolicyService has answered), the streak that slipped and the weapon
  their Gems nearly pay for (`NextGun`: at least half of its price with the gift in; none, their next level). The
  controller opens it once the lobby is clear and holds the daily screen's own opening meanwhile
  (`LobbyController.HoldCalls`); it is a screen of `LobbyController.AddScreen`, whose `HeldGems` the counter holds back.
  `comeback <days> [day]` plays it. **A streak past `DailyRewardsCore.MAX_GAP` slips 7 days, never under day 1**, gift or
  not; the daily screen then says STREAK SAFE! until it is claimed. Check: `tools/lune/comeback.luau`.

### Analytics

`Analytics.md` lists every event and what it answers. What one player did, and why they left, is in their save
(`VisitsService`, `VisitsCore`, the client's `VisitController`; Analytics.md, "Why somebody left"). `AnalyticsEventsService` (global, all three places) is the one
way to Roblox's AnalyticsService; a failure in it never reaches who called.

- **Gold** is counted where it changes: `EconomyService.AddGold` and `TrySpendGold` take an `EEconomySources` and an item.
- **Gems and shards are read off the profile**: the service compares each `DatabaseService.OnProfileChanged` with the
  profile before it, so no write is missed. The write says why with `SetSource(profile, EEconomySources.X, item?)` on the
  draft it changes, which is the very table `OnProfileChanged` hands over (a `DatabaseService.Update` that cloned it again
  would make every source `Unknown`). **A new write that moves either names its source**; `tools/lune/analytics.luau`
  finds one that does not.
- What moved is summed and sent at every fifth wave cleared, as a run ends for a player, and on a timer outside a run.
- **`RunAnalyticsService`** (Game place) works the run's funnel and events out of signals that exist already
  (`RoundService`, `EnemiesService`, `CharacterService`, `EventsService`); `MatchService` tells it when a run begins
  (`Begin`) and ends for a player (`End`, `Leave`, `EndAll`). An event of the run is logged once the next comes or the
  run ends, since nothing says one ended without paying; bosses are looked for once a second, since nothing says one came.
- The onboarding steps done are in the profile (`TProfile.Onboarding`: a version and their names), written as the player
  leaves: one write a session. Changing the steps raises the version (Analytics.md).
- `runCheats.HasUsedCommand` and `IsRunTouched` silence it, apart from the marks the leaderboards read.

### The AFK world (AFK place)

The lobby's code in a place of its own (`AfkCore.IsAfkWorld`), so everything the lobby has works there: the range's
guns, abilities and dummies, every screen, the pads, the player list and head tags.

- Only there: `AfkService` pays every player with a loaded profile Gems and XP each interval (`AfkCore.DEFAULTS`, the
  live `Afk` config key; Premium doubles the Gems), and `AfkController` draws the AFK panel under the HUD's top row
  (`Panel`: the session's clock and totals, a bar to the next payout, LOBBY) and flies each payout into the HUD's Gems
  counter and level plate as a code's do (held back by `HeldGems` / `HeldXp`, which `LobbyController` adds in).
- A client with no input for `AfkCore.REJOIN_IDLE_SECONDS` (19 minutes: Roblox kicks at 20) asks `Afk.Rejoin`, and the
  server moves it to another server of the AFK world with the session's time and totals in its teleport data (display
  only, capped).
- The plaza's AFK keeper (`Workspace.Lobby.Map.Extra.AFKWorld`, its Custom-style prompt `Travel`, its words set in each
  place) takes a player there from the lobby and back; its prompt is drawn in the house look by `PromptController`.
- Results are never shown there (`ResultsService` leaves the run for the lobby).
- Its map is its own (Maps.md section 10): made by `tools/afk/layout.py` from a copy of the lobby's kept in
  `ServerStorage.AfkWorldSource`, the pads standing round the plaza with their ships, invisible walls round it all; lit
  as the lobby is. The beds left in the air float on a force (`AfkController/Levitation`: a client-only bob on the
  server's clock over a field of light).
- The panel's story is `tools/uimatt/Afk.story.luau`, its renders `Assets/ui/afk/preview/`.

### The admin panel

The console's commands to press instead of type, in both places, for whoever the server gave a console.

- **`AdminCore`** (global Shared) is the one list, built the same on both sides from the data tables: a tab, a section, an
  action. An action names its console command and how its arguments are made from `who`, a number, a choice and a line
  typed, its bounds (`TAmount`, `TChoice`, `TText`), whose it is (`Players`, `One`, `Server`), and whether it is dangerous or
  never one's own. One that gives may be taken too (`Take`: the same card with the switch on TAKE); both sides read what a
  press does through `AdminCore.FormOf`. A new weapon, relic, class, store offer (its picture in `OFFER_ICONS`), event
  (with its word in `EVENT_WORDS`), achievement, passive (its section and picture in `PASSIVE_LOOKS`, else OTHER
  PASSIVES) or Index enemy is on the panel by itself. The bar has room for six tabs, so ACHIEVEMENTS is a section of
  PLAYER and the PASSIVES sections are LOOT's.
- **Achievements** go through `gift achievement` / `take achievement` (`AchievementsService.Give` and `Take`). Give
  stamps it as earned (os.time, not the console's 0), so its Roblox badge is given at once and again in the lobby if
  that failed, and the real thing never pays it again; one the console's `achievements finish` gave is stamped and
  badged, not paid twice. Take leaves the prizes and the badge (Roblox has no way for a game to take one back), and
  refuses one whose goal the profile meets: the next judge would finish and pay it again.
- **Missions** go through `gift mission` / `take mission` (`savedThings.OpenMissions` and `ForgetMissions`), in both places.
  Opening writes what playing there would have: every mission before it finished (goal and boss), each one's level passed
  over with the mark a purchase leaves (`IsBought`), and the bosses killed that open its difficulties. So the lock's own
  rules (`MissionsCore.LockOf`) are asked as ever, nothing else has to know of it, and a better best is never lowered. Its
  own goal is left to do. Forgetting takes every mission after it too. `SaveCommandsService.OnMissionsChanged` sends the
  lobby's mission map again. What reads a mission's `IsDone` counts one finished so (Bravo's gives the dap).
- **Titles and emotes** given are the save's `Granted`: `take` removes that and says so when the goal itself is met. One
  title given alone is toasted, several are not.
- **`IsWatched`** is an action pressed to be seen (a dap, a boss and its moves, a story scene, a trick): the panel shuts itself as the answer comes.
- **Pictures are the thing's own** (`potion.Icon`, `shard.Icon`, the shop's for an offer, the Index's for its pages), never a
  white one tinted: the panel kept a plain bottle and shard after every other screen had each one's picture.
- **DAP NOW** (`emote dap`) is `EmotesService.DapAlone`: a pair of the same player twice, there and on the wire; each client
  draws the copy (`EmotesController`'s `joinCopy`), and the match's part takes it as any lucky dap.
- **`Target = "You"`** is an action on whoever presses it, whoever is picked (`AdminCore.NeedsPlayers` is false): the
  commands that only read their runner (`comeback`, `results`, `market`, `crown`, `pad`, ...).
- **Check**: `lune run tools/lune/admin.luau "$PWD"` (every card's command is in its place, words fit their buttons, a
  mission unlocked is open at level 1 and shut again when taken, a full save fits in `Admin.Holdings`' 500).
- **Passives** run `passive <name> <value> who`: the panel's PERCENT is divided by 100 for a share. What a card shows is
  `passives.Console` (the Game place's `runHoldings`), what was set by hand, not the sum of every source.
- **What a player has** is `AdminCore.Holdings`: one number a key, out of their profile, the keys being the actions' own
  (`TAction.Held`), with what is only in the run added by `AdminService.RunHoldings` (the Game place's). The client asks
  (`Admin.Look`) on every press and every 2 s while one player is picked, and each card and the profile strip read their key.
- **`SaveCommandsService`** has `gift`, `take`, `level`, `playas` and `resetdata`: the changes to a draft are
  `Utils/savedThings`' (the lobby's own commands use them too), equipment and offers their services'. Its `OnChanged` is
  what the lobby sends its screens on, and what a match reads its weapons' levels again on (`WeaponService.Reread`: the
  ladder stays the run's). A run takes a level or a class at once: `level class` through `AbilityService.Relevel` (each
  slot keeps its cooldown and the meter its kills), `playas` through `EquipmentService.ChangeClass` and
  `AbilityService.Reload` (what they placed breaks, the meter starts again). The weapon and class cards give through
  `level`, at the LEVEL picked.
- **EVERYTHING** (`gift everything`) is three writes: weapons, gold skins, classes, titles, emotes and the missions, open to
  Hell (`savedThings.GiveEverything`), then
  `EquipmentService.GrantAll`, then `ShopService.GivePasses`, which leaves out of a bundle what the first two gave (a gun
  owned would be refunded in Gems) and shows no receipt. Only `Enabled` content; titles are given as told already, or
  the lobby would toast each.
- **No cooldowns** (`cooldowns off`, the Game place's) is `AbilityService.SetCooldownFree`: a cast pays nothing and its
  slot is ready again at once, and the ultimate's meter is full again once its last cast is no longer out. The flag rides
  on `Abilities.State`, so the client prices and counts down the same; it lasts until they leave.
- **BAN BY NAME** (`banuser`) bans somebody who left already: their rank in the group is asked of Roblox
  (`GroupService:GetGroupsAsync`) for the same outranking rule as `ban`.
  **`DatabaseService.Reset`** seals the profile: whatever this server still had to write (the run they leave) is refused, or
  it would land on the new save. It keeps the receipts: Roblox sending one again would pay it twice.
- **`AdminService`** answers `Admin.Run` (Meta network): the sender has a role (else silence), a budget (12 presses, 6 back
  a second), the action is this place's, the number is inside its bounds (one outside is refused, not bent to fit), the
  players are still here. Players go over as UserIds and reach the command as exact `@Name`s, so a press never lands on
  somebody with a similar name. Then `GlobalCommandsService.Run` asks conch for the command's own permission, runs its
  callback and marks the run as a typed command does. Every press is printed on the server (`[Admin] who: what`).
- **`commandContext`** is what lets one callback serve both: it holds who runs it and where its words go. The last line
  logged is the panel's answer, and an `error` makes it a failure, so a command that did nothing must say so as one.
- **`commandSaves.Write`** is every gift that is kept (Gems, XP, weapons, classes, shards): one write a player, and none of
  them taken off the leaderboards for it.
- **`bodyMoves.Gather`** (`bring`, `goto`) writes the root's CFrame on clear floor round the host, or exactly where they
  stand when none is clear; an anchored body (a pad, a pod, a scene) is left to whoever holds it.
- **`AdminController`** is mounted only once `ConsoleController.IsDeveloper` is known, so nobody else pays for it. A place
  tells it when its button steps aside, how it opens and how far down the top strip reaches (`SetPlace`): the lobby's
  `AdminButtonController` joins it to the lobby's screens through `LobbyController.AddScreen` and `SwapTo`, which is how
  any controller that requires `LobbyController` adds a screen.
- **Admin abuse**: `AbuseCore` lists the kinds, `AbuseService` (global) starts, pays and ends them and tells every other
  server through MessagingService when asked, `AbuseController` (global client) shows the banner (`UI/AbuseBanner`) and steps
  one effect a kind (`Disco`, `Moon`, `Rain`, `Bodies`), and `MatchAbuseService` does what only a match has (the disco's double
  Gold, the rain of Gold, OVERPOWERED's passives, `horde`, `nuke`). The local body's weight and walk go through
  `GlobalClient/Utils/bodyPull`: in a match TimeController lays them on, in the lobby AbuseController writes them. Sizes are
  each client's own (`bodyScale`), GIANT and TINY one table, so one goes straight into the other. LAUNCH holds the walk until
  the body stands again: nobody lands on a roof. **A rain ends itself once its last part is paid** (a clock of its own beat
  that part to it, and a sixth was never paid); what it pays with is `AbuseService.Payers`. **A rain flies a match's own coins and Gems** (`GlobalClient/Utils/lootPieces`, which CoinsController throws too: the pieces, their trails and glints, and the landing sounds on one pitch chain), so every place needs `ReplicatedStorage.Models.Coin` and `.Gem` (`Assets/models/Events/WoodenChest/put_pickups.py game lobby afk`), or it pours plain stand-ins. An announcement is filtered and held to one a minute (Roblox's rule for
  text everybody reads).
- Tested 2026-12-16 after GIVE / TAKE and ABUSE were added, with one player in both places: every kind of give and take,
  missions, a pass and a bundle both ways, hostile requests, kick with a reason, announce, every abuse (a nuke of 20 Mummies
  pays 132 Gold, 263 under the disco), a horde of 100; the reset on a made-up account. Not yet: a second player, a ban
  (Studio refuses them) or another server.
- Tested 2026-12-16 in the Game place, before that: every give, relic and weapon through the network, hostile and flooded requests, and
  with two players (give, god, down, revive, bring, goto, kick); and in the Lobby, every gift and the swap with its other
  screens. **On a join the panel is built before the screen has a size**: `AdminUI.TopFor` keeps the panels a least
  height, or their layout throws and the button never comes (the story's `Joining`).

### UI and the top bar

- **The shared screen parts** (UI.md, "One look, one gesture"): `UI/ScreenMotion` opens and shuts every screen (panels
  drop in top to bottom, titles slide in from the left, a panel's content one short wave of rows, grids a diagonal
  wave, EXIT with the first panel, everything lifting out together); `UI/TabBar` is every tab bar (the daily screen's
  header is the model); `UI/Heading` the rules, window / panel / section titles and gold info words; `UI/DetailParts` a
  details panel's ?, cost block, SHOW / HIDE and slab words; `UI/StatParts` every stat (a row over a level bar, a bonus
  on its band, a stat that levels through `LevelRow`).
- **Phones**: a touch that lands on a button arrives processed, and once it moves inside the thumbstick's area
  `TouchPassController` hands it to the stick (the stick's `TakeTouch`, the button off until the finger lifts; UI.md,
  "Phones"). Below 1080 a frame edge snapped on its own
  (rules gone under the party screen's titles, a Gems tile's edge 2 px on one side and 0 on another, 2026-11-30): hence
  `Components.Border` and `Hairline`.
- **A class bundle's show on the shop's hero card** (`ShopController/Stage/Show`) is one scene run live in a
  ViewportFrame (the game's look, free: of the effects only their parts, laid by each kind's own exported code into the
  viewport's world, or for a class whose look is mostly parts by fresh copies of its own effects modules pointed at the
  viewport, `LichCard`, `GargoyleCard`, `BogCard`, `WitchCard`), filmed offline with the effects for a video (2,000
  Robux an upload: not the default); the same beats play in the SHOP theatre's case (`<Class>Case.luau`). UI.md, "the
  shop's bundle shows", has the order of work, the user's rules (the game's own pieces, measured frame by frame before
  showing, subjects on the picture's side, an animated ending, **no zombie ever standing waiting**, crowds staged by
  when their blow lands, one hit-stop a blow, smoothness measured with `smooth.py`, staging faults with `staging.py`: a
  hero never idle while its summons work, every summon with its own crowd, no crowd walking off) and the engine facts;
  `Assets/ui/shop/show/README.md` the tools. **Its bodies are the match's mummies** (2026-12-14: scene kinds Mummy,
  Cat, Croc, Statue over the data files Basic, Fast, Slammer, Exploding; a Mummy's look picked by where it stands, so
  a film is the same each time), each on its own clip set (`Zombies.PickClips`: a Croc's blow is its Slam, a
  statue's its Fuse), coming in up out of the floor on its Spawn clip; the Director starts the climb early so it is
  on its feet when the scene's 0.5 s drop had it land, and takes it into the crowd's spacing only for that last half
  second (pushed for the whole climb, the Grasp missed a croc it had caught). The theatre's bodies still fall from
  its hatches.
- **The way to a goal** (`Client/Utils/goalGuide`, Game place; VFX.md 140): arrows on the floor (`podGuide`, by `navRoute`'s corners over
  the client's nav grid) and a gold beat on what a mission, an event or a boss's chest asks of this player now, **every thing that stands
  with a trail of its own until it is over** (at most three: two crystals and an event's thing or the pod). `MissionsController` tells it
  when it may show (`Context`), `RestController` when a rest is up; each kind keeps its own goal.
- **Edge marks** (`EdgeMarkController`, Game place): one ScreenGui every system shares for a thing the squad must find.
  A system calls `Add(key, { Picture, Accent, Where, Alarm? })`, `Hit(key)` and `End(key, "Done" | "Lost" | "Gone")`;
  the controller projects `Where()` after the camera's step (Camera + 2, bound only while a mark is up), stands the mark
  over its thing on screen, pins it to a box clear of the HUD's columns, top strip and bottom quarter off it (behind the
  camera, on the side the thing is on), and folds it away while its thing is on screen (its foot, for a tall one:
  `Height`) nearer than its `ShowFrom` (18 studs unless it says), or while its `IsWanted` says no; folded, it comes
  back arriving again. Two marks that would lie over each other step apart (`asideOf`). `Mark` draws it; `Stories/EdgeMark.story.luau` benches it. Every event but the treasure hunt
  adds one from its client kind, each with its own rule (UI.md, "Edge marks", has the table).
- **A squadmate's health** (`HudController/Teammates`, 2026-12-16): a smaller copy of the player's own bar over
  their head, through walls to 250 studs, with no name (the user's), Roblox's own there turned off. It draws `HealthController.HealthOf` on
  a clock of its own (`state.Mates.Clock`), and goes while the body is down or hidden (a pod, a revive). A blow on them
  is heard where they stand (`Sounds.Squad.Hurt`, the player's own takes at half, on Crowd).
- **The screen's edge** (`HudController/Overlays`, read in `updateHealth`, Game place): one wash of colour over the
  world, under every screen-space layer (DisplayOrder -5, the shock's dim -6), reaching 45% of the screen's height in
  from every side on the reference's measured falloff (a bright rim, a long soft tail; `EDGE_FALLOFF`). Its sources:
  the player's own kills white (`EnemiesController.OwnKillAt`, any blow they dealt; a volley no brighter than one kill,
  or a crowd keeps the edge bright all wave; set a little under the reference: brighter, the user found, bothers),
  a hit red by its share of max health (`HealthController.HurtShare`), a heal green (`Characters.Healed`, sent by
  `CharacterService.Heal` to the healed player alone, so regeneration, which rises on `Health`, never flashes), low
  health, the potato's beeps, a wave done, going down. `Overlays.EdgeMix` weighs their colours by strength squared: the
  strongest holds the colour, a fading one hands it on without a jump, a blow over a kill's white reads pink-red.
  Measured off Survive a Million Monkeys (2026-12-12: a kill 0.25 of white at the rim, gone in a straight line over
  0.7 s; a hit gone in 0.25 s; a heal held green); benched over its frames in `Stories/EdgeFlash.story.luau`
  (`Assets/ui/edgeflash`, the reference's flashes beside ours in `preview/`).
- **A camera shake swings** (`CameraController.Shake`, every caller): from rest it is shoved one way at full speed,
  back past rest and out again, each swing smaller, rising at both ends as a pendulum and tipping with it, each new
  shake starting roughly opposite the last. Its first swing reaches where the Perlin noise it replaced peaked on a
  strong draw (0.54-0.66 of a magnitude, where the noise ranged 0.25-0.58 by luck) at about the same energy, so the
  magnitudes and swing counts tuned for the noise hold.
- **A scene gives the camera back on the frame the PlayerModule makes next** (`CameraController.Script(nil)`,
  `ReturnPose`, a held shot's return): the bare camera at the PlayerModule's subject point, at its zoom with its wall
  check (Popper) already applied and its zoom spring put on that zoom, with the shoulder blend kept stepping under the
  scene. The release is carried out at the top of the next frame's step, never where it is asked: a scene ending in a
  `task.defer` wrote the bare camera after the step had drawn the frame, and the hand-back frame was drawn 3 studs off
  (measured 2026-12-14 by reading the camera at PreAnimation, which shows the frame as drawn; a probe in the render
  step reads it before the late write). A scene that sets `CameraType` on its own gives it back under a black cut.
- **TopbarPlus** (`GlobalShared.TopbarPlus`) is vendored v3 with local changes (Butler instead of Janitor, a `PixelSkin`
  feature, its own pad feature off): update it by hand, never from Wally.
- **The controller** (UI.md, "Kill All The Monsters: controller support"): `GamepadController` owns the pad's selection,
  B / LB-RB stacks, menus, rumble and the key stickers; `UI/PadMarker` draws the selection as the UI's own brackets made
  thick, replacing the button's set. A new window is one `GamepadController.Screen` call (where the selection lands, B,
  its tabs, its own pad keys); a new button a pad should reach needs nothing if it uses `Hand.Track`. A window whose
  every other button has a key is walked in its list alone (`List`), and key pictures stay inside their panel.
  `CanvasPosition` is screen px under a UIScale: read and write it through `Scrollbar.Units`.

## Before Calling It Done

### The Giant Hands

One plan a shot (`GiantHandsCore.Plan`: kind, ground, blows by the second), made by the server (`WeaponService/Spells/Hands`, the range's `rangeHands`), told by `NetworkClasses.GiantHands` and drawn by every client from the same numbers
(`GiantHandsController`; `giantHandsPose` the giant hands, `giantHandsBody` and `giantHandsMotion` the holder, `giantHandsFx` / `Floor` / `Held` / `Stone` / `Sounds` the rest). The holder's own shot is drawn at the press and settled by the server's count.
- **Gold is read off the Tool in the hand, never off `WeaponController.Gun`**: that is the plain weapon by its id, with no look told, so the shooter alone saw stone hands beside gold arms while everybody else saw gold (found in the first match played,
  2027-01-01; the film had handed the look over by itself). Any weapon whose effects change with its look asks the same. The models: `Models.GoldGuns.{GiantHands,GiantHand,GiantArm,GiantArmClose}`, each with rigs of its own (`isGoldNear`).
- **Its hands, blocks and bricks are built as somebody takes it** (`giantHandsFx.Warm(isGold)`, from the controller's `track`; each look its own four hands): until 2027-01-01 nothing called it, and the first shot built them in its own frame (worst frame in Studio, medians of five:
  first slam 1.18 -> 0.87 ms, first clap 1.45 -> 0.60). With nobody holding one and nothing of one left, `Step` leaves at once (about 9 -> 3 us a frame). A `Warm` is checked by counting what stands parked before any shot; **to measure a first use in Studio, clone the
  modules**: `execute_luau` keeps them between calls.
- Played 2027-01-01, one player in Studio on a PC: a match (a horde of 120, a loaner in between, both views, both looks) and the range of the AFK place, no script error. Not yet: a phone, two players, a real avatar.

### Studio, playtests and probes

CLAUDE.md keeps the short rules; this is the lore behind them.

- **Driving Studio**: through its built-in MCP server (`Roblox_Studio`: `studio-mcp` in `~/.local/bin` runs Studio's own
  `StudioMCP.exe` under system Wine). Scripts use `tools/studio_mcp.py` (`Studio(place_id)`,
  `.luau(code, "Edit" | "Server" | "Client")`) and, for asset downloads and uploads, its Open Cloud calls with
  `ROBLOX_OPEN_CLOUD_KEY` from `.env`. Several Studios can be connected at once (this game's Lobby and Game, the old
  places), all possibly titled "Place1": `list_roblox_studios` names each with its `(placeId: N)`, and every call takes
  that Studio's `studio_id`. **An effects snippet** (`Assets/effects/*/*_effects.luau`, which builds templates under
  `ReplicatedStorage.Effects`) goes in through it, never pasted into the command bar by the user:
  `python3 tools/studio_mcp.py run game|lobby <snippet> ... --save` runs each in that place's Edit DataModel and saves.
- **Playtests** start and stop with `start_stop_play`; check `get_studio_state` after a start before trusting it. A stop
  can run past the tool's two minutes and answer "Request timeout" having stopped (2026-12-07): read `get_studio_state`
  before stopping again. A console command a probe runs in the first seconds can do nothing without an error (`boss`
  before the run is ready): do it from the server with `execute_luau` on the `Server` (Animations.md section 19), read
  its result and retry. A playtest starts with Studio minimized (2026-12-19, its window Iconic on a hidden desktop).
  **`start_stop_play` can jam** (2026-12-19, a start sent soon after a stop): it answers "Start play hasn't finished
  yet" to every start and stop from then on and nothing runs. Start one from Edit with `task.spawn` of
  `StudioTestService:ExecutePlayModeAsync({})` and end it from the `Server` with `StudioTestService:EndTest(x)`. The windows are titled "Kill All The Monsters - Roblox Studio" (the lobby) and "Game - Roblox
  Studio".
- **Rojo** can stop syncing without a word, and each place has its own `rojo serve` (`pgrep -a rojo`: on 2026-11-29 only
  the lobby's ran, and the Game place's Studio was a day stale): before a playtest that checks a change, look for a line
  of it in Studio (`script_grep`), and push the files with
  `performance/optimization-2026-11-26/harness/studio_sync.py <repo files>` (compares with disk; edit mode only).
- **A pad that reaches the scripts but never moves or jumps the body** = `StarterPlayer.CreateDefaultPlayerModule` left
  on in the saved place (Roblox injects its own PlayerModule beside ours; Rojo did not apply the project's false). Only
  a client probe can read it; the user turns it off and saves.
- **`start_stop_play` answers "Game Started" over a playtest already running** (2026-12-17): it starts nothing and the run is
  somebody else's. `get_studio_state` before it, every time, a minute after the last look too. The user starts playtests of their
  own in the same windows: one nobody in `ListAgents` owns is theirs, so no key and no stop. Another place's Studio (the Lobby's
  range casts every ability) or an offline check goes on meanwhile.
- **The console through keys**: Backquote, wait 0.9 s, `textInput` the command, Return, 0.7 s before the next, `exit` last.
  Through `tools/studio_mcp.py`'s `call("user_keyboard_input", {"actions": [...], "datamodel_type": "Client"})`: an action
  is `{"action": "textInput", "text_inputs": "..."}` or `{"action": "wait", "wait_time_ms": 900}`. A command whose name
  is also a suggestion (`nuke`) needs Return twice: the first picks the suggestion. An argument with a dot goes in
  quotes (`'Settings.IsAutoSkip'`): bare, conch reads the dot as indexing and fails with "could not index nil". **A boss summoned from
  `execute_luau` (`BossIntroService.Arrive`) runs in that call's own copies of the services**: its intro plays for
  clients, but its World holds no characters (nobody standing in the heap was thrown, 2026-12-18): test anything that
  reads the players through the console's `boss`.
  Keys pressed while its box has the focus are typed into it and nothing is cast (`UserInputService:GetFocusedTextBox()` says).
  `god` is a switch: said twice it is off, and the body dies. Abilities cost Gold (`gold 99999`) and the ultimate `ult`.
- **The Lobby's own camera is far from the body** in a playtest nobody clicks through (689 studs, Scriptable, 2026-12-17):
  whatever is skipped by distance draws nothing there and looks broken. Hold `CurrentCamera` by the body from a probe first.
- **`execute_luau` cuts a long answer short** (about 100 KB, with no error but a broken frame): page it, as
  `SerializeInstancesAsync` through base64 needs anyway (a folder of a place saved to a file, 60,000 characters at a time).
- **Playing input** (`user_keyboard_input`, `user_mouse_input`; recheck this list): press and release by KeyCode name,
  pad keys included (`ButtonR2` is the trigger, `ButtonL2` the aim, `Four` the range's fourth gun), except the ones
  Roblox keeps for its menus: `ButtonB` and the d-pad answer "permanently bound to a CoreGUI core action", and the rest are
  heard as a keyboard's, so the game leaves its controller mode. **A controller is played with `tools/studio_pad.py`** (2026-12-27:
  Studio's own Controller Emulator, real Gamepad presses, no window in front)
  (`ButtonL1` / `ButtonR1` open the lobby's screens). A simulated click is pressed and let go inside one frame, too
  short to fire a shot but enough for a button's `Activated`. **Click a button by `instance_path`** (its
  full name from `LocalPlayer.PlayerGui`), after a `moveTo` on it and 250 ms: by x and y no button on the weapons screen answered, with
  the inset added or not (2026-12-21). A screen opened from a probe can have another over it (the daily rewards): shut that first.
  A touch cannot be played: touch is judged on a phone. A
  `keyDown` with no `keyUp` in the same call holds a key across later calls (the trigger held while a probe reads).
- **To hold a gun in the lobby**: from the server, put the root at a booth (`RangeCore.BOOTHS[1]`,
  `CFrame.lookAlong(Vector3.new(48.5, 3, -20.5), Vector3.xAxis)`), wait two seconds for the range to hand the loadout
  over, then tap a slot key. Read the client with a probe that prints on change (Viewmodel.md section 9).
- **When simulated input does not arrive** (2026-11-29: nothing reached the game all evening, no error), have the probe
  do what the input does: `RangeController.Try(gunId, look)` takes a gun at the range,
  `WeaponController.IsTouchTriggerDown = true` holds the trigger, `GuiService.SelectedObject = <a card>` picks a card as
  the pad's selection does, and a button's request is sent through the network module required by its `StarterPlayer`
  path. From `execute_luau` the controllers are a copy, so the request is what works:
  `Network.Client.Range.Try.Fire(gunId, 0)` stood the body at a booth with that gun (2026-12-03). Say that the press
  itself was not made.
- **Probe placement**: a throwaway probe goes in `StarterPlayer.StarterPlayerScripts` and is deleted once its output has
  appeared (deleted straight after the playtest starts, it is gone before the playtest copies the place and never
  runs). One needing `Network` requires it by the `StarterPlayer` path the game uses, and a controller by the
  `PlayerScripts` path, or it gets a second copy. One requiring a client module waits for
  `PlayerScripts:WaitForChild("GlobalClient")` first: a module loaded early can fail to find `GlobalClient`, the failed
  load is cached, and the controllers requiring it fail too.
- **`execute_luau` gets its own copy of every module it requires**, whatever the path: the game's own step never reaches
  it (lightningFx's strands drew and never aged, 2026-12-03), so such a probe drives that copy itself. Its `_G` is not
  the game's either. A server probe that must read or wrap the game's own modules (a profile, a service's function) is a
  `Script` parented into `ServerScriptService` of the running playtest with its `Source` set (it requires the same
  copies), triggered from `execute_luau` through a BindableEvent in `ServerStorage`, printing tagged lines; it lives
  only in the playtest (`require(...WeaponService).Equip(player, EWeaponsIds.M107)` from one arms the player with any gun). Instance reads and network fires work from `execute_luau` as they are. `execute_luau` runs on
  Studio's main thread and freezes it until it yields: keep waits short and yield (`task.wait()`) in long work.
- **Studio's `screen_capture` draws no AlwaysOnTop BillboardGui**, though a plain one is drawn (2026-12-26, two red test
  boards side by side): words missing from a capture are no fault. For the picture, set `AlwaysOnTop = false` on them
  through `execute_luau` on the Client just before it (what is in front of them then covers them), or grab Studio's own
  window (`maim -i <xdotool's id>`), which has them.
- **For a picture, start things over the network, not by the console**, which covers the lower half of the screen and may
  need Return once more to close: a client's event fired from the server (`NetworkMeta.Server.Mutation.Drunk.Fire`,
  `Missions.State.FireAll`) shows its line or banner with nothing in the way.
- **A probe reads the world mid-frame**: a body's parts are moved in the simulation step (an arm posed at
  PreSimulation), bones and effects in PreRender, and a probe's `task.wait` resumes after both, so it pairs this frame's
  parts with last frame's bones, a pair never drawn (2026-12-03: it put a whip's lash 4.8 studs under a floor it never
  went through). Read what is drawn: a part's CFrame recorded at PreRender, composed with the bones' `CFrame *
  Transform` read at Heartbeat (Animations.md 27).
- **A probe that keeps a maximum counts what came before it**: one that tracked the hottest glow across a gun swap read
  18 where the heat rule gave 12 (2026-11-29). Count the cause too (shots, off `WeaponController.FiredAt`) and read the
  value at named moments, before trusting or doubting the game.
- **Printing**: a probe prints on change, with a cap, never every frame (one line every 0.2 s filled a whole output
  read). A cap is spent by whatever prints first (60 lines ran out on the hover's own beats as the keys it watched
  arrived, 2026-12-07): cap high and filter in the reader, or count only the events asked about. `get_console_output`
  has no cursor, so tag a probe's lines and keep only the new ones; read them back whole, filtered and counted, with
  `execute_luau` on the `Client`: `LogService:GetLogHistory()` (each entry's `message` and `messageType`: count the
  errors in the same call). An error thrown every frame fills the output: stop the playtest at the first one. A probe
  wraps its read in `pcall` and stops at its first failure (one that read `SurfaceAppearance.ColorMap`, "lacking
  capability Plugin", threw 543 times in a few seconds).
- **Count what is drawn when it cannot be seen** (2026-12-17): the window hidden, a probe that listed the pooled parts out of their
  park, their scale and their clearness every frame found the horns lost in mid-frenzy, and that every piece was put away.
- **Pictures**: `studio-shot` needs the Studio window on a visible desktop; when it is not, render the clip and the
  camera offline and say it was not seen. The MCP's `screen_capture` of a running playtest has drawn the UI over a black
  world (2026-12-03): judge the look offline then.
- **A probe script that reads or kills bodies builds its jecs query each time** (or `:cached()`): an uncached query
  object is spent after its first loop, and a fight test's kill loop killed 6 bodies in 2,400 frames (2026-12-07).
- **A server probe of the fight** (2026-11-27): a hand of cards owed holds the match's time (`TimeCore.IsPaused`), and
  `EnemiesService.ClearAll` clears the open waves, so the rounds run on and deal more hands: `RoundService.Stop()`,
  `UpgradesService.ResetRun()`, then spawn. Log blows by wrapping `CharacterService.Damage` (health before and after: a
  blow the hurt window took reads 0). A blow dealt before the run begins leaves its window on the old clock
  (`TimeCore.Reset` starts it again at 0): test once `RoundService.Round` is 1 or more.
- **An event started from a probe** (`EventsService.Start(name)` in a probe Script): `false` with no reason is a kind
  that found no spot (the Crusher wants open level floor round a standing player: stand the body on open floor first),
  and a player left alone in the waves goes down and ends the match, whose clock then stops at 0 and freezes every
  event mid-beat (2026-12-11): turn god mode on first (`CharacterService.ToggleGod`).
- **Tricks**: in the lobby they play only inside the range (`RangeCore.IsInside`), the console's too: stand the body at
  a booth first; the range's lane dummies all stand 27 studs or more from a booth. A piece put on through the client's
  `Equipment.Equip` can still be drawn as something else: what is drawn is the look slots' (`TEquipmentSave.Looks`), and
  other sessions' playtests save their own looks to the same Studio profile. Read them from the profile first and dress
  the slot through `Equipment.Dress` (2026-12-04: the Phylactery "worn" and nothing drawn, twice).
- **The test profile is shared**: another session's playtest can leave its class picked (`SelectedClass` is saved as
  the playtest closes). Before measuring a class's look, read `EquipmentWearController.ClassOf` in the probe
  (2026-12-05: a Witch's legs measured as the Lich's glide); to switch it, a server Script in the playtest sets it
  through `DatabaseService.Update` and `ClassesService.SyncEquipped`, and the sessions are told.
- **Other sessions use the same Studio** (2026-11-27: a balance session's probe had stubbed `CharacterService.Kill` in
  the playtest this one was reading, and two runs did nothing with no error). Before a playtest or a live probe,
  `get_studio_state`: one already running is somebody else's, so wait. A `_G` value gone or a small `time()` between two
  calls means the server was restarted under you: stop, do not install the probe again over their run. A playtest that
  behaves as the code cannot: `ListAgents`, ask, and start a fresh one. Tell the busy sessions on this repo
  (`ListAgents`, `SendMessage`) what you patch, wrap a function and call through instead of stubbing it, and stop the
  playtest you started. Never rewrite a whole file another session is in, and never push files it is editing.
- **Saving**: what the Studio MCP creates or sets in a place (an Animation and its id, a model, effect templates) is
  saved without asking (`save_place`: a new place version, never a publish) once the change is in; Studio refuses
  during a playtest (`Busy`), so stop the one you started first. Keep it re-creatable by a script (the Spider's
  `Assets/models/Bosses/Spider/anim/place_build.py clips` for the executions' clips) and say which places were saved.
  The Studio connected at the end of a task may not be the one it started on: `list_roblox_studios` again before a last
  playtest.
