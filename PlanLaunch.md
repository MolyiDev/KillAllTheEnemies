# Launch plan

What is left before the game opens to everybody, written 2026-12-16 from the code and the docs of this repo and of
`../Ballarc` (Studio and the Creator Hub were not opened for it), brought up to date 2026-12-17. The user's own list was maps, onboarding, funnels,
economy, balance and a lot of playtesting; the rest was added from what Ballarc has and this game does not. Each
feature's detail stays in its own `Plan*.md`; this file is the order and the state.

**Nothing is uploaded, created on Roblox, published or bought until the user has reviewed it and said yes** (the user,
2026-12-16). It covers badges (past the free ones of a day they cost Robux), game passes, developer products, images,
live configs and place publishes. Section 5 is the list waiting for that yes.

## 1. Needed before launch

**Not for launch (the user, 2026-12-23):** the Gardener, the scarecrows and their map. The Index's look switcher is dropped for good.

| # | What | State on 2026-12-17 |
| --- | --- | --- |
| 1 | **Maps** | Since 2026-12-23 the first two missions are played on `SpiderCave` (what a live server that cannot read its party's token plays too, `MapsCore.DEFAULT`) and the tutorial on `FossilDig` (`MapsCore.TUTORIAL`), which has no mission of its own until Rescue Bravo or the T-Rex's is built: until then the T-Rex, his equipment set and what asks for him cannot be had. Plan.md puts PirateCove and GrassLands in the Game place, not playable: no entry, no perch check (Maps.md). The tutorial wants the fossil dig as the first map |
| 2 | **Onboarding** | PlanTutorial.md: the story and two offline mockups; the playable tutorial is not built (`TProfile.Tutorial` is saved, nothing reads it) |
| 3 | **Analytics and funnels** | Built 2026-12-16, checked headless, not playtested (section 2) |
| 4 | **Kill switches** | Built 2026-12-16, checked headless, not playtested; work once the three places are published (section 3) |
| 5 | **Save migrations** | None, on purpose, until release. From the first real player on, a change to the save's shape needs one (`DatabaseService`; DocumentService takes a `migrations` list). The save's key changed on 2026-12-17 (8): every profile made before starts again |
| 6 | **Economy and balance** | Done headless 2026-12-16 (section 5, "Balance pass"), every tool run again after it with nothing off; the harder difficulties open on bosses, no longer at wave 50 (Balance.md section 12). What is left needs playing, not numbers |
| 7 | **Playtesting** | Section 4 |
| 8 | **Deleting a player's data on request** | Built 2026-12-17, checked headless, not playtested; the 20 templates are published (2026-12-17, the user's yes) and take effect for the new keys once the three places are published. Every key of one player's data is `User_<id>` (`GlobalServer/Utils/userKey`): the profile, the gift and invite inboxes, the leaderboards, each write storing the id beside it. The daily and weekly boards were a new store every period, which no template can match: each board is one store now, a period's figure stored past its floor (Architecture.md, The leaderboards). Profiles, inboxes and boards all start again under the new keys; what was saved under the old ones is still in the stores, unread |
| 9 | **A test universe** | Moved up from section 6: launch week means fixes, and today every publish and config upload goes straight to players. Made 2026-12-23: private universe 10793605229, its ids in `EPlaceIds`, `UNIVERSES`, `PLACES` and the project files, the config uploaded. All three places published there the same day with `tools/publish_test.py`; not playtested there yet |

## 2. Analytics (3)

**`Analytics.md` is the whole list**: every event and the question it answers. An onboarding funnel (11 steps, for the game
as it is), a funnel a run (16 steps), Gems, Gold and shards by source, and 16 custom events. Checked with
`tools/lune/analytics.luau`: a four-player run to wave 40 sends 107 events in its busiest minute, of 200 allowed. The
tutorial's own steps (PlanTutorial.md section 7) go into the onboarding funnel once it is built.

Nothing is sent from Studio; live, events start with the next publish of the places. To check then: the console's
`analytics` while playing (steps in order, no `Unknown` source), and the Creator Hub's View Events after somebody closes
the game mid run. **A playtest meant to give numbers uses no console command**: one silences the whole squad's run.

## 3. Kill switches (4)

**Built 2026-12-16** (Architecture.md, "Turning something off live", is the page for the day it is needed):
`python3 tools/configs/upload.py --off Weapons "Eye Book"`, `--on` to put it back, `--live` to see what is off, `--names`
for the spellings. What was asked for, and what was in the way:

Live configs exist (`ConfigsCore`, `MainConfig.json`, `tools/configs/upload.py`) with three keys: `Enemies.MaxAlive`,
`Codes` and `Afk`. A bug must be containable from there, with no publish. What is in the way: a record's `Enabled` is read
once as `DataCore` loads, a player who already wears a disabled class keeps playing it (`AbilitiesCore.ClassOf`), only
the treasure events check their record's `Enabled`, and maps, difficulties and Robux products have no flag.

**One config key, `Disabled`**: lists of names by type (weapons, classes, maps, difficulties, enemies, bosses, events,
relics, upgrades, potions, equipment, cosmetics, Robux products) and whole systems (the black market, the weapon pads,
the chests, ...).

- Right away: what is disabled stops being sold, dealt, dropped and spawned.
- From the next run: a disabled weapon is its tier's starter, a disabled class is Human.
- Saves are never touched: players keep what they own, and it is back when the name is taken off the list.
- It can only turn off what the game ships on, never add or turn on something.
- A name the game does not have is refused by the upload, and the last map can never be turned off.

## 4. Playtesting (7)

Built and not played, or only in part (grep the docs for "not played"): missions, titles and every prize claim, the
black market's sale and restock, the weapon pads, the Boulder Run's smoke, the events' newer parts, the crowd going
under and up, the pacing director, Hell's tactics, the cosmetics in a full lobby, the mummies in a long run.

Since 2026-12-17: the planet map (the host's pick, friends' votes, the pods falling toward the place), Break the
Crystals, Guard the Drill, no pods after a boss until the mission is done, its prize as the pod takes everybody home;
the effects' loose pixels as studded voxels in all three places; a new save and the leaderboards on their new stores
(a run's kills and wave on every board, a daily board starting empty at 00:00 UTC, the crowns).

- **Four real players** in one run, from the lobby's pad to the results and back.
- **The user's phone** and a weak PC, a full wave at the cap, a boss and an event.
- **Real purchases**: one of each kind with its item at once, a gift to somebody in the server, two in a row, one just
  before leaving and one as the server shuts down, both there on rejoining.
- **A run that goes wrong**: a player leaving in the pod, the host leaving, joining late, the teleport failing.

## 5. Waiting for the user's yes

Filled in as the work is reviewed.

**Purchase safety** (nothing to upload):

- **A run product that never reached its run: built 2026-12-16** (Architecture.md, Persistence; pictures in
  `Assets/ui/shop/preview/undelivered/`), checked headless, not playtested. The lobby pays it as Gems at its listed price,
  with a card, and a match gives only what was asked for in its own run. Playtest every purchase button in a match first:
  one the server is not told of would pay Gems instead. Publish the three places together.
- DOUBLE GEMS pays what the doubling was worth when that is more than its price, once a run; NUKE is grey with nothing to
  kill and can still be bought (the user, 2026-12-16; both built).
- **Creator Hub: which developer products are Listed.** Listed ones can be bought outside the game. Gifts, run products
  and random items should be Unlisted. Not looked at.

**Deleting a player's data on request** (done; the code works from the next publish of the three places):

- **Published 2026-12-17 (the user's yes), read back: 20 templates live.** `python3 tools/rtbf/templates.py` prints
  them (the profile, the gift and invite inboxes and the six boards, each for Live and Studio, and the old places'
  `Profiles` and `AfkEarnings` saves under `Player_<id>`); `--publish` sends them again after a change, `--live` reads
  back what Roblox has. Publishing replaces the whole list. Until the three places are published, the game still writes
  the old keys, which no template matches.
- The old places' leaderboards, if they had any, are not covered (none found in `research/OldGame`, `OldLobby`), nor
  this game's boards from before 2026-12-17 (keyed by the bare id, the daily ones a store a day): test players only.

**Analytics** (nothing to upload; the next publish turns it on):

- The event list in `Analytics.md`: anything to cut (first `WeaponTaken` and `UpgradePicked`) or add (shop screens opened,
  which needs one more network event; wanted by PlanMonetization.md section 5).

**Kill switches** (the code works once the three places are published; the config is free and goes straight live):

- Then, once: `python3 tools/configs/upload.py Disabled`, which puts the empty lists live.
- An event switched off ends at once if it is running, and a pod that is out leaves (the waves and the boss wait on them).
- A bundle that holds anything switched off leaves the shop until it is back.
- A prize already promised (a daily day, a level) still gives a weapon that is off: owned, usable once it is back.

**The Gargoyle and Mandrake bundles** (films and pictures: `Assets/ui/shop/preview/bundles_launch/`):

- **Gargoyle: created 2026-12-16 at 799** (the user's yes): pass 2123683300, gift 3746624794. In the game's shop from the
  next publish.
- **Mandrake: created 2026-12-16 at 749, 649 since the same day, and the Witch's 699 to 499** (the user's: "different tiers of weapons and classes", then "Sell"): pass
  2126662825, gift 3746818880. In the game's shop from the next publish. Toad Ride is in it.
- Done 2026-12-16, not playtested (films: `bundles_launch/round2/`): the Gargoyle's show flies and its statues wear their
  paint (the models were only wrong in the film, the flight was made plainer in the show too), a class already owned pays
  its Gems price back in every bundle, and no bundle's hero stands behind its card's words (0 s in all five).
- On Roblox now: Premium Rewards (LevelPass) is off sale (2026-12-21: putting it on sale was blocked as a live change
  to wait for the user; since then the shop hides any pass Roblox has off sale, `ShopCore.OffSale`); the Colors pass says 27 colors and
  has 32.
- **Free trials** (Architecture.md, Free trials): the game's own TRY on COLORS alone (a day; the class bundles' one game
  taken out the same day), built 2026-12-19, rendered in rur, not playtested; it needs only a publish. **Roblox's own pass free trials stay
  off on every pass** (checked 2026-12-19: all 18 off): the game turns Roblox's Shop off, where their Try is, and Roblox
  wants a trial to give the whole pass for the whole session. COLORS alone would work with Roblox's (`ShopCore.TRIALS`;
  its start event does not fire yet, a Roblox bug: `Shop.CheckTrials` asks again).

**Badges** (pictures and films: `Assets/ui/achievements/preview/`; rules read 2026-12-16: `tools/badges/README.md`):

- **The first five are made (2026-12-16, the user's yes, 0 Robux)**: Pest Control, Baby Steps, Extinct, Finders Keepers, Party
  Crasher. Their ids are in `EBadges`: publish the places for players to get them. The rest wait for the user's yes.
- `python3 tools/badges/publish.py --create --limit 5` makes a day's free five and stops: the 38 left in eight days for
  nothing, or all at once for 3,300 Robux (`--max-cost 3300`). Every badge is on the game's page from the moment it is made, and shows in the
  order they were made. The ids need a publish to reach players; who earned one before gets it in the lobby.
- The icons' monsters stay a mix: enemies of every type are coming, not only mummies or zombies (the user, 2026-12-16).
- The medal and the badges are a hexagon (the user's pick, 2026-12-16; `Assets/ui/achievements/mockup/shapes/shapes.png`
  has the others). Redrawn, with a done card no longer stamped over its words. Its picture is uploaded
  (`Icons.MEDAL`); not seen in Studio yet.
- The tab: A, the wall of medals (built), or B, a list (`tab_B_rows_not_built.png`). The finish: A, on a stage of its own
  (built), or B, struck where it hangs on the wall.
- **Six hard ones for badge collectors** (the user asked, 2026-12-16), last to be made: NOT A SCRATCH, LONE WOLF, FLAWLESS,
  KING OF HELL, IMPOSSIBLE, 100%. Nothing bought with Robux in the run counts. Play them before their badges exist.
  Each gives a title with its medal before it and an effect of its own, 5,000 to 100,000 Gems, and the biggest finish
  (films: `hardest_*.mp4`). Rendered and checked headless, not playtested.
- The list, the goals and the prizes: 333,300 Gems in all, 210,000 of them the six hardest's (Balance.md section 17).

**Waiting for the user (2026-12-16)**:

1. Make the other 32 regular badges (seven new ones since), five free a day, and hold the six hard ones until they have been played?

**Balance pass (2026-12-16, headless, not played)**: weapon levels count in a run (they did nothing in one), every gun step
is a jump the waves wear down (Balance.md section 9, "The steps as spikes"), every weapon placed again (3), the pads
sell theirs at the top level and only one better than the player's own at its level, the Eye Book quick enough for wave
1, bosses, events and classes (15) set to the new waves, level costs, shard prices, spins and level rewards (18). The
achievement's strike has its own sound (the user's D). The last two levels of a weapon or an ability ask for shards beside
their Gems (Balance.md section 16), not played.

- The difficulties' unlock: checked headless and rendered, not played.
- Play first: a pad weapon on wave 1, each gun step, the first boss, waves 18 to 22 (the hardest stretch before the Minigun).

## 6. Also worth having

| What | State on 2026-12-16 |
| --- | --- |
| **Purchase safety** | Built 2026-12-16, checked headless (`tools/lune/purchases.luau`: crashes, outages and shutdowns on the real services), not played. Roblox is told a purchase was granted only once it is saved; before, a server crash could lose up to 150 s of them. Architecture.md, Persistence |
| **The Gargoyle and Mandrake bundles** | Ready 2026-12-16, rendered and checked headless, not playtested: cards, shows, receipts and store pictures done, hidden until their ids exist (section 5) |
| **Badges and achievements** | Built 2026-12-16: forty-three achievements on ORDERS' third tab, the match's notice, `BadgesService`, the icons. Rendered in rur and checked headless (`tools/lune/achievements.luau`), not playtested. No badge made on Roblox yet (section 5) |
| **An exploit and bug audit** | Ballarc's (`../Ballarc/data/audit/REPORT.md`) found a way for any player to kick anybody from any lobby. **Done 2026-12-21** (`research/Audit-2026-12-21.md`): 15 findings, all fixed, to publish. Left: watch the live server log for `[bodyWatch]` lines on honest players, and go over whatever is added after it |
| **The store page** | Icon, thumbnails, description, social links, the content questionnaire; "Allow Mesh / Image APIs" is on already (the user, 2026-12-23). `../Ballarc/Marketing.md` has what the user liked and sent back in artwork. **The questionnaire declares paid random items**: the black market's restock for Robux (`BlackMarketCore.RESTOCK_PRODUCT`, 39 Robux) is one, its odds shown and kept from players `ShopService.IsRandomRestricted` names |
| **A bans and moderation path** | The console is there for the group's ranks; no ban command. Creator Hub's own bans may be enough |

## 7. Order

1. Kill switches, analytics, purchase safety, the two bundles, badges (2026-12-16, one agent each).
2. Maps and the tutorial, with playtests from now on; the test universe (9), before launch week's first fix.
3. Balance, from the playtests' numbers.
4. The audit, migrations switched on, the store page and its questionnaire, then
   launch.

## Credits owed

- "Heartbeat" by acertingart (https://freesound.org/people/acertingart/sounds/266531/), CC BY 4.0, one beat cut and slowed: the
  tutorial's Cannon wait and Bravo found. The licence asks for the name, the link and the change to be said where players can read it (the game's description).
