# Launch plan

What is left before the game opens to everybody, written 2026-12-16 from the code and the docs of this repo and of
`../Ballarc` (Studio and the Creator Hub were not opened for it). The user's own list was maps, onboarding, funnels,
economy, balance and a lot of playtesting; the rest was added from what Ballarc has and this game does not. Each
feature's detail stays in its own `Plan*.md`; this file is the order and the state.

**Nothing is uploaded, created on Roblox, published or bought until the user has reviewed it and said yes** (the user,
2026-12-16). It covers badges (past the free ones of a day they cost Robux), game passes, developer products, images,
live configs and place publishes. Section 5 is the list waiting for that yes.

## 1. Needed before launch

| # | What | State on 2026-12-16 |
| --- | --- | --- |
| 1 | **Maps** | Only `Baseplate` is in `MapsCore.LIST`. Plan.md puts PirateCove and GrassLands in the Game place, not playable: no entry, no perch check (Maps.md). The tutorial wants the fossil dig as the first map |
| 2 | **Onboarding** | PlanTutorial.md: the story and two offline mockups; the playable tutorial is not built (`TProfile.Tutorial` is saved, nothing reads it) |
| 3 | **Analytics and funnels** | Built 2026-12-16, checked headless, not playtested (section 2) |
| 4 | **Kill switches** | Built 2026-12-16, checked headless, not playtested; work once the three places are published (section 3) |
| 5 | **Save migrations** | None, on purpose, until release. From the first real player on, a change to the save's shape needs one (`DatabaseService`; DocumentService takes a `migrations` list) |
| 6 | **Economy and balance** | `tools/lune/guns.luau` flags 17 guns as not above the one before them since the crowd was spaced out: moves in the ladder, never a retune (Plan.md, "The crowd"). Balance.md section 9 is the order of a rebalance |
| 7 | **Playtesting** | Section 4 |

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

- **Four real players** in one run, from the lobby's pad to the results and back.
- **The user's phone** and a weak PC, a full wave at the cap, a boss and an event.
- **Real purchases**: one of each kind with its item at once, a gift to somebody in the server, two in a row, one just
  before leaving and one as the server shuts down, both there on rejoining.
- **A run that goes wrong**: a player leaving in the pod, the host leaving, joining late, the teleport failing.

## 5. Waiting for the user's yes

Filled in as the work is reviewed.

**Purchase safety** (nothing to upload):

- **What a run product that could not be delivered pays.** Roblox never refunds a purchase the game declines, so one
  whose run ended in a crash before it was answered stays owed, and a paid nuke or heal may go off by itself in a later
  match. Proposed: the lobby pays it as Gems at `ShopCore.RobuxToGems` of its price, with a receipt card.
- **Creator Hub: which developer products are Listed.** Listed ones can be bought outside the game. Gifts, run products
  and random items should be Unlisted. Not looked at.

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
- **Mandrake**: never the Gargoyle's price (the user, 2026-12-16: "different tiers of weapons and classes"): 749 in the
  code, not created. Open: sell it now, or hold it until Toad Ride is built (it has no accessory and no movement).
  `python3 tools/shop/create_bundles.py --create BogMonsterBundle`.
- Approved, in progress: the gargoyles' newest models and the flight in the Gargoyle's show, a class already owned paying
  its Gems price back, the Witch's hero out from behind her card's words.
- On Roblox now: Premium Rewards (LevelPass) is off sale though the shop lists it; the Colors pass says 27 colors and
  has 32. Never turn on pass free trials: the game would keep what a trial gives for good.

**CLAUDE.md**, proposed lines:

- Live configs: the `Disabled` key, and that whatever sells, deals, drops, spawns or takes an id from a client asks
  `SwitchesCore.IsOn` beside `Enabled`.
- The Persistence paragraph, to say that Robux purchases are the one thing saved at once.
- A write that moves Gems, shards or Gold names its source for the analytics, and the new headless checks
  (`purchases.luau`, `analytics.luau`, `switches.luau`, `bundles.luau`).

## 6. Also worth having

| What | State on 2026-12-16 |
| --- | --- |
| **Purchase safety** | Built 2026-12-16, checked headless (`tools/lune/purchases.luau`: crashes, outages and shutdowns on the real services), not played. Roblox is told a purchase was granted only once it is saved; before, a server crash could lose up to 150 s of them. Architecture.md, Persistence |
| **The Gargoyle and Mandrake bundles** | Ready 2026-12-16, rendered and checked headless, not playtested: cards, shows, receipts and store pictures done, hidden until their ids exist (section 5) |
| **Badges and achievements** | Ballarc has `BadgesService` and `tools/badges`; here nothing. In progress, with an ACHIEVEMENTS tab in MISSIONS |
| **A test universe** | `EPlaceIds`' TEST ids are 0 and `upload.py` knows only the live universe, so a config or an update goes straight to players |
| **An exploit and bug audit** | Ballarc's (`../Ballarc/data/audit/REPORT.md`) found a way for any player to kick anybody from any lobby. The same pass over this game, last, once the features stop moving |
| **The store page** | Icon, thumbnails, description, social links, the content questionnaire, and "Allow Mesh / Image APIs" on in the experience's settings (off, every painted cosmetic fails on live servers). `../Ballarc/Marketing.md` has what the user liked and sent back in artwork |
| **A bans and moderation path** | The console is there for the group's ranks; no ban command. Creator Hub's own bans may be enough |

## 7. Order

1. Kill switches, analytics, purchase safety, the two bundles, badges (2026-12-16, one agent each).
2. Maps and the tutorial, with playtests from now on.
3. Balance, from the playtests' numbers.
4. The audit, migrations switched on, the store page, then launch.
