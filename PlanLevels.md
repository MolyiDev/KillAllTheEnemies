# Level rewards and chests (plan)

Design 2026-12-04; the level road is built (section 9) with the prizes that exist today, chests not yet. The player's
level gets rewards, a free row and a paid row, most of them chests whose contents are random. It is the game's first
source of skins. There is no seasonal battle pass.

## 1. The user's calls

- **No seasonal battle pass.** The level stays what it is: permanent, never reset, opening maps
  (`MapsCore.UnlockLevel`), shown on the head tag and the lobby's player list. The rewards go on it.
- **Rewards are mostly chests, random inside**, not a track where each level has a hand-placed prize.
- **A purchase adds a second row of rewards** (a chest at level 10 only for players who bought it).
- **Skins come from chests and the level road**, and only 10 to 20 of them are special skins.

## 2. What a battle pass is (research, 2026-12-04)

- A season (Fortnite: about 10 weeks) has its own tiers, filled by play XP and challenges. A free track gives a few
  rewards; a premium track, bought once a season, gives all of them. Buying late grants every premium reward already
  reached. Fortnite's pass returns more V-Bucks than it costs, so a player who finishes one can buy the next.
- **The pass's level resets every season; the account level is a separate number.** Apex lists the battle pass level
  among what resets each season.
- Every season brings new skins made for it, and alternate styles of them fill later tiers. Until 2024 Fortnite's pass
  items never came back; since August 2024 they may return to the shop 18 months or more after the pass ends, with no
  promise.
- Roblox's own Season Passes package works the same way: each tier is an XP threshold in the pass's own XP.

Sources: [Epic, pass progress](https://www.epicgames.com/help/c-34254770/c-33726977/a19736825?lang=en-US),
[Epic, passes explained](https://www.epicgames.com/help/c-34254770/c-33726977/a20455513?lang=en-US),
[Epic, do pass items return](https://www.epicgames.com/help/c-34254770/c-33726977/a24243351?lang=en-US),
[EA, Apex seasons](https://help.ea.com/articles/apex-legends/seasons-and-updates),
[Roblox, season pass design](https://create.roblox.com/docs/production/game-design/season-pass-design),
[Roblox, Season Passes package](https://create.roblox.com/docs/resources/feature-packages/season-passes).

## 3. Why a level road instead

A seasonal pass needs a counter of its own beside the level, a new reward list and 20 to 50 new rewards every season,
mostly skins: for a solo developer the content is the hard part, not the code. A level road reuses the level, and
chests let it run forever: a new skin joins a chest's pool and every chest opened after that can give it.

What it gives up: it sells once per player, where a seasonal pass sells every season. Nothing stops adding sales later
(chests sold directly, a seasonal event, Gem bundles).

## 4. The level road

- **Two rows on the same levels.** The free row is everybody's; the premium row needs the purchase.
- **The schedule is fixed, only the contents are random.** The player sees what the next levels give (that preview is
  what keeps them playing and what sells the premium row); what comes out of a chest is the random part. Example
  shape, numbers to be balanced: a free reward every level (Gems most levels, a chest every 5th), a premium chest
  every level or every 2nd.
- **The level never ends**, so the road is a written list up to some level (50?) and a repeating rule past it (a chest
  every 5 levels on each row).
- **Premium is a game pass, not a developer product.** A developer product can be bought again and again, which fits
  only something that resets. The level never resets, so the premium row is a one-time unlock owned for good: a game
  pass, in `Entitlements` like `DoubleXp` and `Vip` (`ShopCore.HasPass`).
- **Buying late pays out everything passed.** A player who buys at level 40 claims every premium reward from 1 to 40.
  Premium rewards already reached stay on screen, locked, never hidden: "12 chests waiting" is the best pitch.
- **The level plate at the top** (`LobbyController/Hud`) opens the road.

### The pace today

A level is 100 Xp. Every cleared wave pays `RoundCore.Tune.ROUND_XP_PERCENT` = 4 (a boss wave the same), doubled by
the `DoubleXp` pass (`ShopCore.RunXpScale`): **25 cleared waves a level**. The daily spins (`SpinsCore`, 25 and 50 Xp
prizes) and codes (`CodesService`) pay Xp too. How generous each row is gets set after measuring how many levels an
hour of play gives (`tools/lune/run.luau` has each wave's seconds).

## 5. Chests

- **Kinds**, for example: a weapon skin chest, an equipment skin chest, and a supply chest (Gems, spins, potion brews,
  boosts).
- **No duplicates.** A skin chest rolls only skins the player does not own; with none left it pays Gems instead.
- **The pool is mostly recolors and styles**, which are cheap: in the skin system a recolor is one more look on the
  same gun or piece (`TGun.Skins`, `TEquipment.Skins`). The 10 to 20 special skins are the rare rolls, or set on
  milestone levels.
- **No equipment pieces**: pieces come only from bosses and bundles (PlanEquipment.md section 1). Chests give
  equipment skins.

### Paid random items (Roblox's rules)

A chest a player got through Robux, even indirectly (the premium row, or Gems that can be bought), is a paid random
item:

- **The odds of every prize are shown before paying** (items with the same odds can share one line).
- **A restricted player** (`ShopService.IsRandomRestricted`, PolicyService's `ArePaidRandomItemsRestricted`) gets no
  paid chest: a fixed prize instead, as the passes' extra spins already do (`ShopCore.ExtraFreeSpins`).
- Chests from the free row need neither.

Sources: [Roblox, paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items),
[DevForum, the guidelines](https://devforum.roblox.com/t/guidelines-around-users-paying-for-random-virtual-items/307189).

## 6. The inventory

Most of it already has a home:

- **Skins**: owned per gun and per piece (`TProfile.Loadout.SkinsOwned`, `Equipment.SkinsOwned`), picked on the
  weapons screen's skin strip and the equipment screen's swatches. A chest's skin is written there.
- **Potions**: in the Mutation Lab (`TProfile.Mutation.Potions`), each with its own Id, rarity and matches left, so
  they do not stack like items.
- **New**: what waits to be opened or used, as counts: `Items = { WeaponSkinChest = 2, XpBoost = 1 }`, and how far
  each row has been claimed (rewards are claimed in order, so a level a row is enough):
  `LevelRewards = { Free = 12, Premium = 0 }`. Both nil until their first write, so no store wipe.

The bag screen shows the chests and boosts with OPEN, and maybe the potions; potions and skins stay saved where they
are.

## 7. Prizes

Ready now (the system exists):

- Gems.
- Spins (random: the rules of section 5).
- Potion brews (`Mutation.BrewsBought`) and Mutation energy.
- An Xp boost for some matches (`ShopCore.RunXpScale`), and a Gem boost (new: Double Gems is a pass today).
- Free revives (`EProducts.Revive`).
- Gun and equipment skins and their recolors.

New cosmetics, each a small system:

- Turret and barricade skins (`DefenseService`).
- Kill effects: how a player's kills burst or turn to ash.
- Lobby emotes.
- Trails, in the lobby or in runs too.
- Back-gun displays (`BackGunService`).

## 8. The user's calls still open

- Bullet or tracer colours: they clash with "a gun's colour is how it fires" (VFX.md 46), so only as part of a skin.
- Classes or guns from the road: today they come from Gems, bosses and bundles (PlanEquipment.md sections 7 and 8).
- Titles or name tags: turned down for bundles.
- The premium pass's price, and whether `Vip` includes it.
- The road's shape (how often each row pays, where the written list ends) once the pace is measured.

## 9. What is built (2026-12-04, rendered in rur and played in Studio)

The user's calls: the prizes that exist today for now (chests come later as their own task), and two rows with the
premium one locked behind a pass.

- **The rule** (`LevelRewardsCore.RewardAt`, the same on both sides): from level 2, Gems on every level (50 + 10 a
  level, at most 400 from level 35), a daily spin every 5th, a Mutation Lab brew every 10th, 1,000 Gems every 25th.
  The premium row pays twice (2,500 on a 25th); where paid random items are restricted its spins and brews are 150
  Gems each. Spins go to `Spins.Bought`, brews to `Mutation.BrewsBought`.
- **Saved**: `TProfile.LevelRewards = { Free, Premium }`, the last level claimed on each row (nil until the first claim).
- **The pass**: "Premium Rewards", game pass 2108227587 (`EGamePasses.LevelPass`, created 2026-12-05 through Open Cloud,
  **off sale** until the level rewards are published), and a `ShopCore` offer ("PREMIUM REWARDS", 499 Robux) shown in
  the shop's passes. Its gift copy is developer product 3739864146 ("Gift: Premium Rewards", 499 Robux, `EProducts.GiftLevelPass`,
  off sale with the pass). Its
  icon is `Assets/ui/store/pass_level_pass.png` (`make.py`). **The price** (the user's pick, 2026-12-04): premium pays
  about 9,400 Gems, 4 spins and 4 brews by level 25 (400 to 550 Robux in the shop's Gems and spins) and 27,000 Gems, 8
  spins and 8 brews by level 50 (1,100 to 1,500), so a level 25 player buying it gets about their money's worth at
  once and it pays on after; 299 gave too much, and it stands over VIP (349) as the richest pass.
- **Server**: `LevelRewardsService` (State and Claimed on the Meta network; a claim pays a row up to a level, or both
  rows up to the player's level, worked out again inside the write).
- **Screen**: `LevelRewardsController` (Screen, Road, Card), opened from the level plate, which wears the lobby's "!"
  while any reward waits (on the badge's bottom left corner: its top stands 10 px under the screen's top). The road
  runs down the screen, one row a level (its node on a line filled to the player's place, the free card, the premium
  card), in every list's scroll; only the rows in view are built, and the line only over them, so level 400 costs what
  level 4 does. The road starts 3 rows over the first reward waiting (`Parts.RoadStart`), so what was claimed long ago
  is gone from it: its length is what waits and the 10 levels ahead. The line between the player's node and the next one
  fills with the XP into the next level, its count beside it (the user: on the line, not on the card). CLAIM ALL claims both rows; a card's CLAIM claims its row up to it. A claim's
  first 14 cards strike one after another as the scroll rides them (each card's Gems burst from it where it is seen),
  the rest with the last. With only premium rewards left and no pass, CLAIM ALL turns gold into CLAIM ALL PREMIUM
  (how many wait, the price) and prompts the pass. The road's cards, CLAIMs, plaques and UNLOCK have no corner
  brackets (the user: they overlapped on hover and looked wrong there).
- **Console**: `levels set <level>`, `levels pass` (give or take the pass), `levels reset`.
- Previews: `Assets/ui/levels/preview`; story: `tools/uimatt/LevelRewards.story.luau`.
