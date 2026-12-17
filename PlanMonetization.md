# Offers and spending (plan)

The user, 2026-12-14: the game is for 16+ / 18+ players and competes with games that tune their offers hard; offers
should be shaped by how much a player spends, and come at the moments they are most likely to buy. This is the plan
for that, from the research below. Nothing here is built yet.

## 1. The line

- **Built:** offers chosen and timed by what a player has bought and how they play: which pack, at what size, at the
  moment it is most wanted (a revive the second they are down, power before a boss, keeping a run after a wipe).
  That is what the big free-to-play games do in the open, and most of the revenue is there.
- **Not built:** the fight made harder, or a player killed, because a model says they will pay now; difficulty read
  from what they spent. It is deception about the game itself, and the risk is concrete: the FTC took $245 million
  from Epic in 2022 for dark patterns that tricked players into purchases, with an order against charging through
  them; the EU's Digital Fairness Act proposal (November 2026) lists manipulative interface practices to ban and puts
  in-game shops under scrutiny; a University of Sydney study (2026) has already named Roblox's top earners for
  deceptive purchases. And players find rubber-banded deaths fast: the trust and the reviews go with them. The pacing
  (Utils/director) reads only how a player plays.

## 2. Who sees what (segments)

Kept per player in the profile, refreshed at each session's start (the research: combine what they buy with how they
play, and keep segments current):

| Segment | Who | Offers |
| --- | --- | --- |
| Never paid | no Robux purchase | the Starter Pack (exists: 99 R$) in their first 3 to 5 sessions, for 3 to 5 days; the cheapest revive; nothing else unasked |
| Paid once | one purchase | a second, better-value pack a few days later; the revive at its normal price |
| Regular | a purchase every week or two | bundles a tier up from their usual, a season of looks, the VIP pass (exists) if not owned |
| Big spender (top few %) | most Robux over 30 days | the exclusive and the biggest (limited cosmetics, the champions' things): uniqueness over discounts, as the research says whales buy |
| Lapsed payer | paid before, nothing for 21+ days | one welcome-back pack, once |

A segment changes WHICH packs and how big, never the price of the same item (a personal price for one product is
what the EU's rules single out).

## 3. When (moments)

Each one a toast on the side (memory: unasked offers are toasts), never a screen over the fight, and each at most once
a run unless the player opens it:

1. **Down**, while teammates still stand: the revive (exists: `EProducts.Revive`, `QuickRevive`), at once, as the
   Google Play / Kongregate guide says a continue offer should come: the moment it is needed.
2. **The wave before a boss** (RoundCore.BossRoundOf): a boost for the fight (a relic, a potion) on the pod's rest.
3. **A wipe** (MatchEnded): keep the run (a paid revive of the squad) with the wave reached and the record it would
   beat on it: what they lose, in numbers they already earned.
4. **A best run's end** (NEW BEST): a celebration pack, the moment they feel strongest.
5. **A boss's chest opened**: the next chest tier for Gems, then Robux (Balance.md section 16's numbers). The user,
   2026-12-15: "the 'one more chest' after the boss prize is genius"; its top is the mythic chest (section 6).

Pressure the player meets in the fight stays the director's, and never changes because an offer is up.

## 4. What makes them work without lying

- **Scarcity that is true:** a limited time that really ends (the starter pack's 3 to 5 days), stock that is really
  limited (the black market's restock, PlanBlackMarket.md). No fake countdowns or fake stock counters (the DFA's list).
- **Loss told in the player's own numbers:** "wave 37, your best is 34" on the keep-the-run offer.
- **Streaks and returns:** the daily rewards and missions (exist) feed a reason to come back; a streak saver for Gems.
- **Prices shown in Robux** for anything bought with Gems that Robux bought (the DFA proposal's real-money value).
- **Paid random items** behind PolicyService (memory: paid random items policy).

## 5. To measure

- Each offer's views, buys and revenue per segment, and the run's length and returns after it (an offer that sells but
  shortens sessions is a loss).
- A/B tests with comparable groups, held over weeks, never a change read off one day.
- Analytics through AnalyticsService (the rbx-instrument-analytics skill) and the `MainConfig.json` keys to tune
  without a release (Live configs).

## 6. The user's additions (2026-12-15)

The user likes the whole plan above, and adds:

- **A mythic chest** for the "one more chest" offer, for later: a new model, bigger than the others, with heavy
  effects, animations and sounds of its own, "so it feels extremely good". It starts from the Legendary Chest's kit
  (`Assets/models/Events/LegendaryChest`). A chest with random contents bought with Robux, or with Gems that Robux can
  buy, is a paid random item: behind PolicyService (section 4).
- **The button that sells what is missing wobbles**, whenever the player tries something they cannot pay for:
  - any purchase without the coins for it (the run's weapon, health and ability cards; a chest for sale; the lobby's
    Gem prices): the button to get more wobbles (the HUD's Gold packs, the lobby's Gems);
  - the ultimate pressed with its meter not full: its CHARGE NOW wobbles (`EProducts.ChargeUltimate`).

  Today the refused card itself shakes (`Motion.Shake`: `AbilityColumn`, `HudController/Upgrades`) and the Gold counter
  answers; the offer does nothing. One shared gesture in `UI/Motion` for every screen. It is a light invitation beside
  the card's hard knock, which stays the refusal (UI.md: "a refusal is a jolt, not a swing").
- **Pads to go straight to a final tier 4 weapon** ("just like SAMM does": `ui/SAMM/WeaponPad.png`). **Built
  2026-12-15** (Architecture.md, "The weapon pads"); run in a Studio match by probe (it came up, followed, opened its
  purchase, handed the weapon over and the next run took it back), not played by a person yet. The user's rules: the weapon is for
  that run only; it is always better than the one the player has and one they do not own; it starts at a Rare or an Epic
  and goes up in rarity along the run while they do not buy it; with the best weapon in the game there is no pad.
  "The player always have the thought of 'I should buy this?'".
  - **One product at one price for every weapon** (the user's, 2026-12-15): "OP Weapon - one run only", 79 Robux
    (SAMM's RPG is 80), `EProducts.RunWeapon` 3746553157, created and on sale. The pad climbs to better weapons, so each
    is a better deal than the last. **The pad itself says only OP!** (the user: "there is too much text"): Roblox's
    dialog tells the price and the one run. Its icon is still Roblox's grey box.
  - **One pad a player, that follows them** (the user's, from SAMM: "mostly to not have the map full of pads"): the map
    has points, and the pad is at the nearest.
  - **"Better" is measured** (`WeaponPadCore.POWER`, `tools/lune/guns.luau`): the pad offers only what is dearer and
    scores higher. Since 2026-12-16 (the user's: "it should always give me something
    better", holding a fully upgraded weapon) what it sells comes at the top loadout level and is compared with the
    player's own at the level they have it; nothing at least 5% stronger, no pad. Every last-tier weapon's score now
    rises with its price.
  - **Round 3** (the user's, 2026-12-15, on seeing it in a match): the weapon the size it is held at, the pad about a
    player wide (7.6 studs across to 4.4), bought by a held prompt and not by standing on it, and OP! small in the world
    ("they should feel optional"), never of one size on the screen.
  - **It comes up, moves and changes its weapon in silence** (the user's, 2026-12-16: "its really bothersome how I walk
    and its appearing with a sound everytime"). It sounds only for what the player does at it: the upgrade pod's strip
    charge a level as its prompt is held, the unlatch as the purchase opens, the Crusher's pay as it is bought.

## 7. Order of work

1. The segment in the profile and its refresh (a migration once live: DatabaseService).
2. The down revive toast and the keep-the-run offer (products exist).
3. The boss-wave boost and the NEW BEST pack (new products).
4. The whales' exclusives (new looks: PlanCosmetics.md).
5. Analytics and the A/B switch.
6. Section 6's additions, in the order the user picks: the wobble is the smallest; the mythic chest is for later.

Sources: [FTC, Epic Games settlement](https://www.ftc.gov/node/80648),
[GamesRadar on the $245M order](https://www.gamesradar.com/fortnite-developer-ordered-to-pay-dollar245-million-to-players-tricked-into-making-unwanted-purchases),
[Lewis Silkin on the Digital Fairness Act and games](https://www.lewissilkin.com/insights/2026/11/12/come-on-now-play-fair-what-the-digital-fairness-act-means-for-video-games-102o9e6),
[Pinsent Masons on the DFA](https://www.pinsentmasons.com/out-law/analysis/digital-fairness-act-proposal-puts-video-game-monetisation-models-in-focus),
[University of Sydney on Roblox purchases](https://www.sydney.edu.au/news-opinion/news/2026/05/17/inside-the-pay-to-play-world-of-roblox-targeting-children-.html),
[Google Play and Kongregate on offer timing](https://android-developers.googleblog.com/2016/08/5-tips-to-help-you-improve-game-as-a-service-monetization.html),
[GameAnalytics on personalized offers](https://www.gameanalytics.com/blog/personalizing-offers-for-in-app-monetization-crazy-panda),
[Roblox monetization docs](https://create.roblox.com/docs/en-us/production/monetization).
