# Analytics

What the game tells Roblox Analytics, and the question each thing answers. Everything goes through
`AnalyticsEventsService` (`src/Global/Server/Services/`), in all three places; a run's is worked out by
`RunAnalyticsService` (`src/Game/Server/Services/`) from the run's own signals. Read it in the Creator Hub, Analytics:
Funnel, Economy and Custom (Explore); "View Events" there lists the last ones in about real time, the charts take up to
24 hours.

**Nothing Roblox already tracks is logged**: sessions, retention, devices, where players come from, Robux. **A name is
always a name** (`Witch`, `Hard`), never an id. At most three fields an event.

**One day picked in a funnel's date range is one hour of it**: the address gets `minTime` = `maxTime`, midnight UTC (21:00 the evening before in
Argentina), so a handful of players from before that day's update (2026-12-29: 24 sessions, 29% past wave 10, where the day after the update
had 157 new players and 56%). Set `maxTime` in the address to the last hour wanted, and `filter_CustomField3=First` for new players.

## The run funnel

`Run`, one session a player a run (PLAY AGAIN is a new one). **Where do runs end, wave by wave, and do new players get
past the first ones?**

| # | Step | Done when |
| --- | --- | --- |
| 1 | `Started` | The run begins for them |
| 2 | `FirstKill` | Their first kill |
| 3 to 5 | `Cleared1`, `Cleared2`, `Cleared3` | The wave is cleared with them in the run. Most new players quit here |
| 6 | `Cleared5` | |
| 7 | `FirstPodPick` | Their first upgrade card, picked or dealt as the pod's time ran out (`UpgradePicked` says which) |
| 8, 9 | `Cleared10`, `Cleared15` | |
| 10 | `BossArrived` | Wave 20's boss is up |
| 11 | `BossBeaten` | It falls |
| 12 | `WentOn` | They stayed past the rest after it. Who does not may have extracted, a good end: `RestChoice` and `RunEnded` say |
| 13 to 16 | `Cleared30`, `Cleared40`, `Cleared60`, `Cleared100` | 40 and 60 are the second and third bosses' waves |

Break it down by the fields of `Started` (Roblox reads them off the first step alone): **1** map and difficulty
(`Baseplate Normal`), **2** class, **3** which of their runs it is (`First`, `Second`, `Later`). **`First` is the funnel
of new players.**

- A wave counts as cleared, never as reached: the opening waves can be skipped the moment they start.
- Roblox counts every earlier step as done once a later one comes, so nothing a run can skip is a step. The first
  purchase is an event of its own (`FirstBuy`).
- **Who comes in late** (a friend's invite, after wave 1) is in no funnel: their first step could be wave 12. Their end
  is `LateRunEnded`. A revive on the results goes on with the same session.

## The playtime funnel

`Playtime`, one session a visit, **across every server a teleport takes the player through**. **How many are still here at
each minute, and did an update move it?** 46 steps of Roblox's 100: `Joined`, then `1 min` to `45 min`, one each (the user's
pick, 2027-01-01), so the step's number is its minute plus one.

- **Field 1** (off `Joined`): `First visit` or `Later visit`. `First visit` is the curve of new players.
- **The clock** is the seconds on our servers, loading in, from the lobby to the tutorial to a run and back
  (`VisitsService.PlayOf`; a stay that goes on with a visit keeps `VisitAt` and `PlayedBefore` in the save). The AFK world's
  time counts for nothing, nor does the black between two places. Gone over 3 minutes, or back after quitting: a new visit.
- **It says when, never why**: that is the run's funnel, the onboarding's, `Left` and the visits. Never put a minute inside
  one of those: Roblox counts every earlier step as done, so a slow player's `5 min` would clear waves they never cleared.
- **Before it existed**, read off the saves (978 new players' first visits, 2026-12-29 to 2027-01-01, 2,498 of 3,672 saves
  read): 1 min 81%, 2 67%, 3 49%, 4 38%, 5 31%, 7 22%, 10 14%, 15 8.5%, 20 4%, 30 1%. Left in the tutorial 34%, after it and
  before a first match 26%, in that match 23%, before seeing the game 14%.

## The onboarding funnel

Once a player, for good. **Where exactly do we lose somebody who opened the game for the first time?** Every step is
something everybody passes, whatever they do (Roblox counts each earlier step as done once a later one comes): what a
player may do or not (move, shoot, press a prompt themselves) is `TutorialBeat`'s, below. 70 steps of Roblox's 100,
version 3 (`ONBOARDING_VERSION`; 2026-12-26, with the Revolver as the lobby's gift). A step is told where it happens:

| # | Steps | Done when (where) |
| --- | --- | --- |
| 1 | `Joined` | Their profile is open in the lobby, the first time (AnalyticsEventsService) |
| 2-3 | `LobbyLoaded`, `SentToTutorial` | Their client says its loading screen is drawn, past any pre-roll ad, then the teleport to the tutorial's run went out (LobbyTutorialService). The gap is the lobby's load |
| 4-6 | `ArrivedInTutorial`, `TutorialLoaded`, `TutorialScreenLifted` | The Game place has their profile, their client its assets, their loading screen lifted (MatchService). 3 to 4 is the teleport |
| 7-17 | `SceneQuietEvening`, `SceneDeadRising`, `SceneRexBurst`, `SceneCommandDeck`, `SceneToThePod`, `SceneTheDrop`, `SceneTheLanding`, `PodHit`, `SceneInsideThePod`, `DecoyAsked`, `DecoyThrown` | The intro: each numbered scene as it starts on their client (PlanTutorial.md, "The scenes, numbered"), the dig's beats, the pod's hit, the Decoy's prompt and the throw (TutorialService) |
| 18-44 | `PodOpened`, `DecoyPopped`, `Wave1Started`, `Wave1FirstKill`, `Wave1Cleared`, `GunOffered`, `GunBought`, `Wave2Started`, `ScanCalled`, `Wave2HalfDead`, `Wave2Cleared`, `CrystalAsked`, `StandStarted`, `StandHalfway`, `TRexArrived`, `TRexIntroOver`, `CannonAsked`, `CannonCalled`, `TRexDown`, `ShardTaken`, `PodCalled`, `PodLanded`, `PodBoarded`, `SceneLiftOff`, `ScenePhoto`, `SceneDigAfter`, `TutorialOver` | The story, beat by beat on the server's clock (TutorialService's phases), the escape's scenes on the client's word. Where the waves are counted (`TutorialCore.COUNTS_WAVES`) `Wave2Started` is the second's and `ScanCalled` to `Wave2Cleared` the third's; switched on for live, the funnel takes a new version: "When the counted waves go live", below |
| 45 | `SentToLobby` | The teleport home went out (MatchService) |
| 46-56 | `ArrivedInLobby`, `LobbyScreenLifted`, `WeaponsAsked`, `WeaponsOpened`, `GiftGunAsked`, `GiftGunTaken`, `CharacterAsked`, `CharacterOpened`, `DecoyLevelAsked`, `DecoyLevelTaken`, `LobbyIsTheirs` | The lobby's two gifts: each button lit, each page open (the client's word, `Lobby.TutorialSeen`), each gift had (the profile), the lobby handed over. Between `LobbyScreenLifted` and `WeaponsAsked` stand the run's results, until LOBBY is pressed |
| 57-67 | `PadEntered`, `PartyMade`, `SentToRun`, `ArrivedInRun`, `RunLoaded`, `RunStarted`, `RunScreenLifted`, `FirstWaveStarted`, `FirstKill`, `FirstWaveCleared`, `FirstRunOver` | The first real run, from a pad (or a party joined) to its end: the results, a pod home, or RETURN TO LOBBY |
| 68-70 | `BackInLobby`, `SecondRun`, `SecondRunCleared5` | Back, and a second run to wave 5 |

How far a first run gets is the Run funnel broken down by `First`, not here.

- **Who never had the tutorial is counted no further** than the step before it (`GATES`): a friend's match first, a
  teleport that kept failing, the tutorial switched off, or in it three times and never through it (`TutorialMissed` says
  which). Past `TutorialOver` only who finished it is counted. So every later step is somebody who played it all.
- **The tutorial's run is no run** in the Run funnel or the economy: no `Started`, no `RunEnded`, no Gold told
  (`unsavedRun`). Left half way, the next join sends them to it again, from the landing once they
  have seen it (`Tutorial.HasLanded`), from the start before that; steps done already are not told twice.
- **`OnboardingLeft`** says, every time a player before the end of their first run leaves a server without being sent on
  (one who gave up on a teleport that never took them counts: `StuckTeleport`, below),
  the step they had last done and how long they stood on it: the funnel counts a player once, this every time.
- `tutorial run` (the lobby's) plays all of it as a new player does, but a console command silences the analytics.

**Changing the steps**: put the names in their place in `ONBOARDING_STEPS`, raise `ONBOARDING_VERSION`, and call
`LogOnboarding(player, "Name")` where each is done; `tools/lune/analytics.luau` fails on a step no server code tells and
plays a whole first session through every one of them, and `tools/lune/tutorial.luau` on one told out of order or never.
Roblox keeps one step number a player for good, so:

- The steps each player has done are saved by name (`TProfile.Onboarding`), with the version they began under. Whoever
  began under another version is logged no further, or their next step would count every new one before it as done.
- Read the dashboard from the day of the change on: an older range mixes two lists (Roblox shows a warning on the step).
- Players with runs saved from before the funnel are never in it.

### When the counted waves go live (`TutorialCore.COUNTS_WAVES`)

Today it is on in Studio and the test places alone, and the steps keep version 3's names so both ways pass the checks. In
the publish that switches it on for live, all of it together (72 steps of 100 after it):

1. `TutorialCore.COUNTS_WAVES = true` (or the constant and its other branches taken out).
2. `ONBOARDING_STEPS` (`AnalyticsEventsService`), between `GunBought` and `CrystalAsked`: `Wave2Started`, `Wave2Cleared`,
   `Wave3Started`, `ScanCalled`, `Wave3HalfDead`, `Wave3Cleared` (now `Wave2Started`, `ScanCalled`, `Wave2HalfDead`,
   `Wave2Cleared`).
3. `ONBOARDING_VERSION` 3 -> 4: who began under 3 is logged no further, so nobody is counted on both lists.
4. `TutorialService`: the phases' names (`More = "Wave2Started"`) gain `Third = "Wave3Started"`; a wave's end tells
   `Wave2Cleared` for `More` and `Wave3Cleared` for `Third`; its half `Wave3HalfDead`; a skip or a shortcut past them tells
   them in this order.
5. `lune run tools/lune/analytics.luau "$PWD"`, then `tools/lune/tutorial.luau` with every player: both fail on a step told out
   of order or never. The table above: 18-46, and every later row two on.
6. Read the dashboard from the day of that publish on (an older range mixes both lists). Nothing is made on it by hand.

## The economy

**Are Gems, Gold and shards earned and spent at the rate the prices assume, and on what?** Three currencies (Roblox takes
ten). `Gems` and `Shards` are the profile's, `Gold` the run's. A shard's seven types are one currency, told together in
the balance and apart in field 3.

**They are added up, never sent a change at a time**: a kill pays Gold many times a second. One event a source and item:

- In a run, Gold and Gems as waves 5, 10, 15... are cleared, and everything as the run ends for that player (shards only
  then, so their band is the one the run ended in).
- In the lobby every 60 s, in the AFK world every 10 minutes, and as a player leaves.

So an event's amount is the sum, its balance the wallet when it went out, and **the count of events means nothing**: read
amounts.

| Field | Holds |
| --- | --- |
| Transaction type | Roblox's own, below |
| Item (`itemSku`) | What was bought when it is a weapon or a class, else the source's name |
| 1 | The source, below |
| 2 | Where: the wave band (`1-5`, `6-10`, `11-15`, `16-20`, `21-40`, `41-60`, `61+`), `Lobby` or `AFK` |
| 3 | Which one paid (the event, the code, the offer), a shard's type (`Basic`, `Boss`...), or what was bought when it is an ability, a potion, a chest or a good of the stall (`BOUGHT_IN_FIELD`) |

**Earned**

| Source | Currency | Type | Field 3 | From |
| --- | --- | --- | --- | --- |
| `Kill` | Gold, Shards | Gameplay | the shard type, `Teammate` for Gold off a teammate's kill | Kills, jackpots in |
| `Wave` | Gold, Gems | Gameplay | | A wave cleared |
| `Event` | Gold, Gems | Gameplay | the event | The run's events |
| `Chest` | Gold, Gems | Gameplay | | A boss's chest |
| `Relic` | Gold | Gameplay | the relic | Goblin Purse's interest |
| `Extract` | Gems | Gameplay | | The bonus for going home after a boss |
| `Order` | Gems | Gameplay | | Daily and weekly orders (`Mission` before 2026-12-17) |
| `RunMission` | Gems | Gameplay | | The mission a run was for, paid as a pod takes the player home |
| `Achievement` | Gems | Gameplay | | Counted as the player looks at ORDERS and gets it, as an order's |
| `Index` | Gems | Gameplay | | |
| `LevelReward` | Gems | Gameplay | | Both rows |
| `Dissolve` | Shards | Shop | the shard type | A potion dissolved |
| `DailyReward`, `Comeback`, `Spin`, `Afk` | Gems | TimedReward | | |
| `FreeReward` | Gems | Onboarding | the step | Like, group and the rest |
| `Invite` | Gems | Onboarding | | A friend's first join |
| `Code` | Gems | Code | the code | **Which code brought people back** |
| `Robux` | Gems, Gold | IAP | the offer | Packs, bundles, and what a purchase already owned is paid back as |
| `Gift` | Gems | IAP | the offer | Given by another player |
| `DoubleGems` | Gems | IAP | | The results' doubling, bought or by its ad |
| `Undelivered` | Gems | IAP | the product (`NukeAll`) | A purchase for a run that never reached it, paid as Gems in the lobby: each is a run that failed a buyer |
| `StallSale` | Gold | Gameplay | the relic sold into the trader robot's shredder |

**Spent**

| Source | Currency | Type | Item |
| --- | --- | --- | --- |
| `Weapon` | Gems (the lobby), Gold (a run's ladder and its levels past it) | Shop | the weapon; for Gold in field 3 (since 2027-01-01) |
| `WeaponLevel` | Gems, Shards (the last two levels) | Shop | the weapon, in field 3 (since 2027-01-01; an item until then) |
| `Class` | Gems | Shop | the class |
| `Box` | Gems | Shop | (the box is field 3) | A cosmetic box: its price less what the pieces already owned paid back, one event a press |
| `AbilityLevel` | Gems, Shards (the last two levels) | Shop | (the ability is field 3) |
| `PotionSlot` | Gems | Shop | |
| `PotionBag` | Gems | Shop | (a slot of the bag of potions held) |
| `MarketWeapon` | Shards | Shop | the weapon (the shard type is field 3) |
| `Brew` | Shards | Shop | (the potion is field 3) |
| `Health` | Gold | Shop | |
| `Chest` | Gold | Shop | (the chest is field 3; it was the item before 2026-12-31) |
| `Ability` | Gold | ContextualPurchase | (the ability is field 3) |
| `Reroll` | Gold | ContextualPurchase | |
| `Stall` | Gold | Shop | (the good on the trader robot's stall, a relic, an upgrade card or an ability, is field 3) |
| `StallDice` | Gold | ContextualPurchase | |

- **`Unknown`** is a change whose code names no source: a gap to fill. Gems and shards are read off every change of the
  profile, so one can be unnamed but never missed. `SetSource(profile, EEconomySources.X, item?)` inside the write names
  it; Studio warns of one without, and `tools/lune/analytics.luau` lists them. Gold names its source in every
  `EconomyService.AddGold` and `TrySpendGold`.
- Gold left as a run ends is gone, and is not logged as spent.

## Custom events

| Event | Value | Fields | Answers |
| --- | --- | --- | --- |
| `RunEnded` | wave reached | result, map and difficulty, wave band | **How and where runs end.** Results: `Wiped`, `Extracted`, `LeftToLobby` (the button, with the run going on), `LeftStanding` and `LeftDowned` (gone from the server). Many `LeftDowned`: waiting for a revive loses players |
| `LateRunEnded` | wave reached | the same | The same, for who came in on a run under way: is joining a friend worth it |
| `RunMinutes` | minutes | result, map and difficulty, party size (`Party of 3`) | Is a run the length we want, alone and in a squad |
| `ClassRun` | wave reached | class, result, map and difficulty | Which classes go far, and which nobody plays |
| `WeaponTaken` | its level | tier, weapon | Which weapons are brought to runs and which are dead. Four a run |
| `FirstBuy` | wave | what (`Weapon`, `Health`, `Ability`, `Chest`, `Reroll`), which of their runs | Do new players find that Gold is spent, and when. Runs started less these never bought anything |
| `TutorialBeat` | seconds it took | the beat (a story phase: `Wave`, `Upgrade`, `Shoot`, `Charge`, ...; `Decoy`; `FirstMove`, `FirstShot`), how it ended | **Did the new player do it, or did the show do it for them?** `Played`, `Pressed` (the prompt by themselves), `PressedForThem` (its ladder ran out), `Ignored` (never done: the server went on), `Helped` (GOOBER's ray ended a wave they were not fighting), `Stuck` (forced on), `Left` (RETURN TO LOBBY in it), `Skipped` (held to skip: `Rex`, his arrival; the phase held in after the Cannon's press, `Charge` to `OnePod`, with `Escape` after it; `Escape` alone; or `Intro` with the seconds of it they sat through; the scenes a skip runs past are not told to the onboarding funnel, though Roblox fills in the steps before a later one). Many `PressedForThem` on one prompt: it is not understood |
| `TutorialMissed` | 1 | why: `Invited`, `Failed`, `NoAnswer` (the teleport neither started nor failed in 30 s), `GaveUp`, `SwitchedOff` | New players who start with no tutorial, and why |
| `OnboardingLeft` | seconds on the step | the last step done, where (wave band, `Lobby`) | **Every drop before a first run is over**, with how long they stood there |
| `Left` | seconds on that server | why, where (wave band, `Lobby`, `AFK`, `Tutorial`), the screen open (`Shop`, ..., or `None`) | **Why do players leave, new or not?** Every time somebody leaves the game (never one a teleport took on). The causes are below |
| `PlayerDeath` | wave | what downed them, class, wave band | Which enemy or event kills, when, and whom. An event's blow is the event's name |
| `BossFight` | seconds | boss, outcome (`Beaten`, `Wiped`, `Left`), map and difficulty | Is each boss too hard, too easy or too long. One a player in it |
| `RestChoice` | bosses beaten | choice (`Extracted`, `ExtractedEarly`, `SentBack`, `LeftEmpty`), `Boss 1` to `Boss 4+` | Is the extraction bonus worth taking, and does anybody notice the pod. `ExtractedEarly` is home with the run's mission not done (its prize left behind, since 2026-12-20): many of them, a mission too long or its prize too small |
| `MissionGoalDone` | wave | mission, `First` or `Again`, map and difficulty | **Where players stop in the story.** Each mission asks for the one before it finished, goal and boss (2026-12-24): many `First` of one and few of the next, with its level reached, is a wall. Counted as its goal is done; who then beats its boss is `BossFight`'s `Beaten` |
| `EventEnded` | 1 | event, `Completed` or `Missed`, wave band it came in | Which events players fail or ignore. `Completed` is being paid by it |
| `UpgradePicked` | 1 | card, rarity, `Hand` or `Auto` | Which cards nobody wants, and (`Auto`) how many never reach the pod |
| `OrderDone` | 1 | board, order | Which orders nobody finishes (`MissionDone` before 2026-12-17) |
| `AchievementDone` | 1 | achievement | The same for achievements |
| `Offer` | 1 | offer, stage (`Shown`, `Asked`, `Tried` (its free trial begun), `Bought`), wave band | Of who saw it, who bought it. `Revive` and `DoubleGems` are shown on the results (a doubling earned by its ad counts as `Bought`); `QuickRevive`, `RunWeapon` (the pads) and `MythicChest` (the trader robot's, also `Shown` as its stall opens) are asked for. `Mission Drill`, `Mission Bravo` and `Mission TRex` (a mission opened before its level) are `Asked` on the mission map. The other Robux products are on Roblox's own pages |
| `Comeback` | days away (1 for `Taken`) | `Back` or `Taken`, `Gift` or `No gift` | How many come back after 3 days or more and after how long, and whether the gift is taken |
| `MarketVisit` | 1 | `Walk` or `Called`, `Bought` or `Nothing` | Does a visit to the Queen end in a purchase |
| `CannotAfford` | 1 | kind, item, where | **What players want and cannot pay for**: a price too high, or the next thing to offer. Once a session for each thing, 20 at most. Kinds: `Weapon`, `WeaponLevel`, `MarketWeapon`, `Class`, `AbilityLevel`, `PotionSlot`, `RunWeapon`, `RunHealth`, `RunAbility`, `Reroll`, `Chest`, `Stall` (a good on the trader robot's stall), `StallDice` |

Left out on purpose: daily claims and codes (the economy has them by source), potions drunk, relics found, titles,
levels gained (no decision waits on them yet), and the shop's screens opened (only the client knows; it needs a network
event as `CannotAfford` does, and is the next worth adding: PlanMonetization.md section 5 asks for each offer's views).

## Why somebody left, and what one player did

Roblox's charts have no names and come up to a day late. **The visits** answer "what did this player do, and why did they
go?" by name, the moment they leave: each save keeps its last ones (`TProfile.Visits`, `VisitsCore`, `VisitsService`).

- **A stay is one server**: the place, the device and its window, how long the load took, a line for each thing done (the
  tutorial's steps, runs, waves, downs, bosses, screens and for how long, Gems got and paid, Robux prices shut or paid,
  trials, what they could not afford), and at its end the cause and how they were just then (seconds since a press, FPS,
  ping, memory, the screen open, Roblox's menu open, seconds since a teleport set off). Stays joined by a teleport are
  one visit.
- **How it ran** (since 2026-12-30): `FPS by wave: 1:58 2:55 / 1:40`, each wave's mean, a `/` between runs (the last 60 waves
  or so), and a line for each graphics they had, `Graphics: Automatic, drawing 70%` (100% is a phone's or a PC's norm on
  Automatic, 70 and 40 what a low frame rate brought it down to, any other the player's own level).
- **Read them** with `python3 tools/visits.py` (everybody of the last 24 hours, or by username; needs the Lobby place
  open in Studio) or the console's `visits <username>`. Written every 2 minutes as they play, and as they leave.
- **What the client says** (`VisitController`: every 10 s and as a screen opens) is only written down, never acted on.
- A console command silences `Left` and never the visits, which say one was used.

The cause, the first that fits (`VisitsCore.CauseOf`). It is what shows, never what they thought: Roblox says only
whether somebody was kicked.

| Cause | Means |
| --- | --- |
| `Kicked` | By the game (a restart, a save that would not load) or by Roblox |
| `SentOn` | A teleport took them within 20 s: no drop, no event |
| `StuckTeleport` | They waited 20 s or more on a teleport that never took them. The 20 s is a guess until the live numbers are in: many here, with their next stay beginning soon after in the save, means it is too short |
| `StillLoading` | Their loading screen never lifted |
| `WentSilent` | Their game had not been heard from for 25 s: a crash, a lost connection, or the app put away. High memory on a phone points to a crash |
| `Downed` | On the floor in a run |
| `Idle` | Nothing pressed for a minute |
| `AfterLosing` | Within a minute of their squad falling |
| `Lag` | Under 15 FPS or over 400 ms |
| `InScreen` | With a screen open: field 3 says which |
| `Playing` | None of these |

**They can never fill a save.** Roblox takes 4,194,304 characters a key; the visits stop at 40,000 (1%): 10 visits, 60
lines a stay of 80 characters, the oldest going first (`VisitsCore.Limits`; `tools/lune/visits.luau` plays 400 full stays
into it). **Nor can the rest of it, however long somebody plays** (`tools/lune/savesize.luau`, 2026-12-25): a save holds
each thing of the game once and a count beside it, never a list of what was done, so playtime only makes numbers longer.
Every part full and every number at its longest is 149,000 characters (3.6%). **Only new content makes it longer**: a key
is full at 84 times today's (at 31 times for a developer's damaged save, which keeps its own backup). With all of
today's content added again every year for 10 years and 104 codes a year it is 635,000 (15%), that damaged one 1,595,000
(38%). A save past 2,000,000 all the same drops its visits first and logs an error.

A new screen gets a line in `VisitsCore.SCREENS`, by its `GamepadController.Screen`'s `Name`, else its `Gui`.

## What is never sent

- **Studio**: Roblox takes nothing from it. The console's **`analytics`** prints every event in the server's output as it
  would go out, there and on a live server.
- **A console command** silences its runner until they leave that server, and in a match **everybody in the run** until
  the next one: a run with a wave skipped or an event called is not a run anybody played. `imacheater` lets
  its runner through (the console says so as a command silences): then whatever they do with commands is in the numbers, so
  it is for seeing the events arrive, never for a playtest. What was sent before the command stays, so that run looks like one that was quit.
  **In a playtest you want numbers from, use no command but `analytics`, `kick`, `nav`, `switch` and `titles`.**
- What a command gives (Gems, shards, Gold) is never logged, but it is in the wallet afterwards: the balances and
  purchases of an account that used one are not a player's.

## Limits

Roblox's (its docs, read 2026-12-16); past the first it drops events without a word, past the others it files the rest
under "Other".

| Limit | Roblox | Ours |
| --- | --- | --- |
| Events a minute | 120 + 20 a player | about 9 a player on average (one of them the minute played), 117 in the busiest minute of four players' run to wave 40 (200 allowed) |
| Custom event names | 100 | 17 |
| Funnels, steps in one | 10, 100 | 3, 70 |
| Currencies | 10 | 3 |
| Transaction types | 20 | 8 |
| Items (`itemSku`) | 100 | 91 at the very most (2027-01-01: the weapons' levels and what a run's Gold buys ride field 3 too, so the ten weapons achievements give, never bought with Gems, are never told; the Dragon neither. Until then each run weapon level was an item of its own, "<weapon> level", which the check did not count), since the chests ride field 3 too (until then they were items). A kind of thing with many names (abilities, potions, the stall's goods, chests) rides field 3 (`BOUGHT_IN_FIELD`), so a new weapon or class that is sold is what fills it: **nine names are left** |
| Field combinations | 8,000 | a few hundred |

`lune run tools/lune/analytics.luau "$PWD" [events]` plays a four-player run to wave 40, a late joiner, a quit, a first
session across the places and a console command through the real code, checks the steps, that each currency adds up to
its wallet, and the limits, and with `events` prints one player's. Run it after changing anything here.

## Adding an event

Only for a decision it would change. Then: a `Log...` function in `AnalyticsEventsService` (names for fields, a wave by
its band, never a number or an id), called by the server where the thing is done; capped with `isCapped` when a client
can ask for it over and over; a line in this file.
