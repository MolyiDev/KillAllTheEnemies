# Level rewards and chests (plan)

Design 2026-12-04. The level road is built (section 9) with the prizes that exist today; **chests are not built**. The
player's level gets rewards, a free row and a paid row, most of them chests with random contents: the game's first
source of skins. There is no seasonal battle pass.

## 1. The user's calls

- **No seasonal battle pass.** The level stays permanent, never reset, opening maps (`MapsCore.UnlockLevel`), shown on
  the head tag and the lobby's player list. The rewards go on it.
- **Rewards are mostly chests, random inside**, not a track of hand-placed prizes.
- **A purchase adds a second row of rewards.**
- **Skins come from chests and the level road**, only 10 to 20 of them special skins.

## 2. What a battle pass is (research, 2026-12-04)

A season (Fortnite: about 10 weeks) has its own tiers filled by play XP and challenges; a free track gives a few
rewards, a premium track bought once a season gives all, a late buyer gets every premium reward already reached, and
Fortnite's pass returns more V-Bucks than it costs. The pass level resets every season, apart from the account level
(Apex). Each season brings new skins; Fortnite's pass items may return to the shop 18 months or more after (since
August 2024). Roblox's Season Passes package works the same way.

Sources: Epic's help on [pass progress](https://www.epicgames.com/help/c-34254770/c-33726977/a19736825?lang=en-US),
[passes](https://www.epicgames.com/help/c-34254770/c-33726977/a20455513?lang=en-US) and
[returning items](https://www.epicgames.com/help/c-34254770/c-33726977/a24243351?lang=en-US);
[EA, Apex seasons](https://help.ea.com/articles/apex-legends/seasons-and-updates); Roblox's
[season pass design](https://create.roblox.com/docs/production/game-design/season-pass-design) and
[Season Passes package](https://create.roblox.com/docs/resources/feature-packages/season-passes).

## 3. Why a level road instead

A seasonal pass needs a counter beside the level and 20 to 50 new rewards every season, mostly skins: for a solo
developer the content is the hard part. A level road reuses the level, and chests let it run forever (a new skin joins
a chest's pool). It sells once a player where a pass sells every season; other sales can come later (chests sold
directly, a seasonal event, Gem bundles).

## 4. The level road

- **Two rows on the same levels**: the free row everybody's, the premium row behind a **game pass** (a one-time unlock
  owned for good, never a developer product, which suits only what resets).
- **The schedule is fixed, only the contents are random**: the player sees what the next levels give (what keeps
  them playing and sells the premium row).
- **The level never ends**: a written list up to some level and a repeating rule past it.
- **Buying late pays out everything passed**, and premium rewards already reached stay on screen, locked, never hidden
  ("12 chests waiting" is the best pitch).
- **The pace**: a level is 100 XP up to level 20, then 5 more each up to 300 (`PrizesCore.XpOf`, 2026-12-22); a cleared wave pays `RoundCore.Tune.ROUND_XP_PERCENT` (4), doubled by `DoubleXp`,
  so 25 cleared waves a level; daily spins and codes pay XP too. Each row's generosity is set from how many levels an
  hour of play gives (`tools/lune/run.luau`).

## 5. Chests

- **Kinds**, for example: a weapon skin chest, a cosmetic chest, a supply chest (Gems, spins, brews, boosts).
- **No duplicates**: a skin chest rolls only what the player does not own; with none left it pays Gems.
- **The pool is mostly recolours and styles**, cheap to make; the 10 to 20 special skins are the rare rolls or sit on
  milestone levels.
- **No equipment pieces**: pieces come only from bosses and bundles (PlanEquipment.md section 1). Equipment skins were
  removed (committed 2026-12-07); worn looks are cosmetics now (PlanCosmetics.md).

### Paid random items (Roblox's rules)

A chest got through Robux, even indirectly (the premium row, or Gems that can be bought), is a paid random item:

- **The odds of every prize are shown before paying** (prizes with the same odds can share a line).
- **A restricted player** (`ShopService.IsRandomRestricted`, PolicyService's `ArePaidRandomItemsRestricted`) gets a
  fixed prize instead, as the passes' extra spins do (`ShopCore.ExtraFreeSpins`).
- Chests from the free row need neither.

Sources: [Roblox, paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items),
[DevForum guidelines](https://devforum.roblox.com/t/guidelines-around-users-paying-for-random-virtual-items/307189).

## 6. The inventory

- **Gun skins**: owned per gun (`TProfile.Loadout.SkinsOwned`), picked on the weapons screen's skin strip; a chest's
  skin is written there. **Cosmetics**: `CosmeticsOwned` (EquipmentService).
- **Potions** stay in the Mutation Lab (`TProfile.Mutation.Potions`, each its own Id, rarity and matches left).
- **New**: what waits to be opened or used, as counts (`Items = { WeaponSkinChest = 2, XpBoost = 1 }`), nil until its
  first write so no store wipe. A bag screen shows chests and boosts with OPEN.

## 7. Prizes

Ready now: Gems, spins (random: section 5's rules), potion brews and Mutation energy, an XP boost for some matches
(`ShopCore.RunXpScale`), free revives (`EProducts.Revive`), gun skins, cosmetics. New: a Gem boost (Double Gems is a
pass today). Each a small new system: kill effects (how a player's kills burst or turn to ash), lobby emotes, trails,
back-gun displays (`BackGunService`).

## 8. The user's calls still open

- Bullet or tracer colours: they clash with "a gun's colour is how it fires" (VFX.md 46), so only as part of a skin.
- Guns from the road: today they come from Gems, bosses and bundles (PlanEquipment.md sections 7 and 8). A class does since
  2026-12-31: the Dragon at level 250 (`TClass.LevelPrize`), in place of that level's Gems.
- Titles or name tags: turned down for bundles.
- Whether `Vip` includes the premium pass.
- The road's shape once the pace is measured; the chests themselves (section 5).

## 9. What is built (2026-12-04, rendered in rur and played in Studio)

- **The rule** is `LevelRewardsCore.RewardAt` (both sides): from level 2, Gems every level (50 + 10 a level, at most
  400 from level 35), a daily spin every 5th, a brew every 10th, 1,000 Gems every 25th (since 2026-12-29 snacks and
  spins on top of Gems, shards with the brews, slots on three piles: Balance.md section 12); the premium row pays twice
  (2,500 on a 25th); where paid random items are restricted its spins and brews are 150 Gems each. Saved as
  `TProfile.LevelRewards = { Free, Premium }`, the last level claimed on each row.
- **The pass**: "Premium Rewards", game pass 2108227587 (`EGamePasses.LevelPass`) and its gift product 3739864146
  (`EProducts.GiftLevelPass`), both 499 Robux and **off sale** until the level rewards are published; icon
  `Assets/ui/store/pass_level_pass.png`. **The price** (the user's pick): premium pays about 9,400 Gems, 4 spins and 4
  brews by level 25 (400 to 550 Robux of the shop's Gems and spins) and 27,000 Gems, 8 spins and 8 brews by level 50,
  so a level 25 buyer gets their money's worth at once; 299 gave too much, and it stands over VIP (349) as the richest
  pass.
- **Server**: `LevelRewardsService`; a claim pays a row up to a level, or both rows up to the player's level, worked out
  again inside the write.
- **Screen**: `LevelRewardsController` (Screen, Road, Card), opened from the level plate, which wears the lobby's "!"
  while a reward waits. Rules the user set: the XP into the next level fills the line between the player's node and
  the next, its count beside it (on the line, not on the card); the road's cards, CLAIMs, plaques and UNLOCK have no
  corner brackets (they overlapped on hover); only rows in view are built, so level 400 costs what level 4 does. With
  only premium rewards left and no pass, CLAIM ALL turns gold into CLAIM ALL PREMIUM and prompts the pass.
- **Console**: `levels set <level>`, `levels pass`, `levels reset`. Story `tools/uimatt/LevelRewards.story.luau`,
  previews `Assets/ui/levels/preview`.
