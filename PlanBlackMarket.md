# The Black Market

Planned 2026-12-13 from the user's ask: another way to get weapons, sold by the Spider Queen in a lair under the lobby,
for the shards monsters drop instead of Gems, six weapons at a time restocked every 30 minutes, so there is always
something to wait for and something to miss (Grow a Garden's seed shop). Nothing here is built yet.

## 1. The decisions

- **The seller is the Spider Queen**, in her own lair under the lobby, on her web. The six weapons on sale hang from it
  in silk cocoons.
- **The currency is the souls the Mutation Lab already uses, renamed SHARDS** (section 2): no new currency. Every kill
  of a kind that has `TEnemy.Energy` already drops them (`PotionsCore`, saved in `TProfile.Energy` by kind).
- **Six cocoons, restocked every 30 minutes**, the same in every server: the stock is worked out from the clock (section
  3), so it needs no save and "the Mythic is in the black market now" is true for everybody.
- **Three ways to pay** (the user's, 2026-12-13):
  - shards, for what is in a cocoon now;
  - Robux, for any black-market-only weapon at any time, in stock or not, from a list (Grow a Garden's seed list);
  - Robux for a **restock**: a new roll of six for the buyer alone until the next half hour. It is a paid random item,
    so it is **shown only to players allowed to buy one** (`ShopService.IsRandomRestricted`) and shows its odds.
- **The restock is the buyer's alone** (the user's pick over a whole-server restock): nobody else's stock changes.
- **The weapons screen sends the player there**: a weapon sold only at the black market opens no offer card; its press
  moves the player's body into the lair (section 5), as a gun Gems do not buy opens its card today.
- **It sells existing Gems weapons and a few of its own.** Selling only new weapons would need many more than six before
  the rotation means anything, each a full model, effects and sounds; the Gems weapons give it a full pool on the first
  day, and the black-market-only ones (section 7) are the rare finds that make players check back.

## 2. Shards (the rename)

The lab's souls become **SHARDS** (the user's pick, 2026-12-13): the pieces each monster drops from the crystals in its
body. Not "crystals": the world already has crystals that are things, not money (the meteor's, which pay Gold and Gems,
and the Siege's), and a currency of the same name would mix them up. **Words and pictures change; save keys do not**
(`TProfile.Energy` stays, keyed by enemy `Name`), so no migration.

- **Each kind's shard is a rough broken piece in its monster's colour** (`TEnemyEnergy.Color`), never cut like the Gem:
  to a kid both are shiny stones, and the Gem is the one bought with Robux. One white picture the UI tints to each
  kind (`EIcons.Shard` in `EIcons.Soul`'s place). Checked beside the Gem and the meteor crystal: a raw broken piece
  where those are a jewel and a growth.
- **What changes**: the lab's screen and tray ("PICK 2 SOULS", "SELECT SOULS", "+12 SOULS", "THE BREW FIZZLED: CHECK
  YOUR SOULS AND BREWS": `Lobby/Client/Controllers/MutationController/*`), the match's drop chip ("+3 SLAMMER SOULS",
  `Game/Client/Controllers/MutationController`, and its `Soul` cue's name), the drop's effect in the match (a shard
  flying, not a soul), `PotionsCore.SoulWord`, the Index's POTIONS page, the potions' descriptions that say soul,
  Commands.md (`potions energy`).
- **What does not**: the Lich's soul fire and Lich Aura, the Soul Jar trick, the Phylactery, the Skull Staff's soul, the
  Doom passive. They are the Lich's story, not the currency.
- **The Crystal Siege's SOULS read CRYSTALS** (the user's, 2026-12-13): the kills fed into its crystal. Only the panel's
  label and the console's words changed; the code keeps `Souls`.

**Done 2026-12-13** (step 1 of section 11): every word and picture above, with the shard picture
(`Assets/ui/rendered/shard.png`, its prompt in `STYLE.md`, `EIcons.Shard` on page 19) in the soul's place in the lab,
the match's chip and the Siege's panel (the equipment screens keep the soul as their aura stand-in), and the console's
`potions shards`. **A shard flies from its kill into the chip** (Game `MutationController`'s `Flight`; the drop now
carries where the body died, `Mutation.EnergyDropped`): it pops up out of the body white-hot and spinning, hangs, bends
home on the Gems' recipe and is counted as it lands; a blast's shards of one frame land a kind at a time; the chip is
as wide as its words. Filmed offline by `Assets/ui/shardflight/film.py` (the same numbers); not played in Studio.

## 3. The stock

**The pool** is built from `DataCore.Weapons.All` (so a disabled or date-held weapon is never in it): every weapon with
a price that a player can buy, leaving out the starters, the bundle weapons (`Bundle`), the Plus weapon
(`IsPlus`), the daily prize (`IsDailyPrize`) and the free reward (`IsFreeReward`), plus every black-market-only weapon
(`TGun.IsBlackMarket`, section 7). Today that is 23 Gems weapons:

| Tier | Uncommon | Rare | Epic | Legendary | Mythic |
| --- | --- | --- | --- | --- | --- |
| 1 | UZI 700, Revolver 900 | Multi Pistol 1,200 | Fireball 1,500 | Hand Crossbow 1,750 | Spatula 2,000 |
| 2 | SMG 2,000, Pump Shotgun 2,600 | Auto Shotgun 3,400 | Whip 3,800 | Boombox 4,200 | Dice Cup 4,500 |
| 3 | AK-47 6,000, Sniper 7,000 | Grenade Launcher 8,000 | Freeze Ray 10,000 | Lightning Staff 12,000 | Electric Guitar 14,000 |
| 4 | Heavy Sniper 12,000, Machine Gun 13,000 | | Harpoon Gun 18,500 | Laser Cannon 21,000 | Eye Book 26,000 |

(Gems prices from the data files on 2026-12-13.)

**The six cocoons**: one weapon from each tier (cocoons 1-4) and two from any tier (5-6), never the same weapon twice. A
new player and an old one both find something for the step they are on.

**The roll**: each cocoon picks a rarity by weight, then a weapon of that rarity (and tier) evenly. First guess, to be
set in section 8: Uncommon 40, Rare 25, Epic 18, Legendary 11, Mythic 6. A black-market-only weapon is rolled by its own
rarity like any other, so with few of them each one is rare to see.

**The clock**: the window is `floor(server time / 1800)` (`Workspace:GetServerTimeNow()`, the same on every side), the
roll a `Random.new` seeded from the window number and a constant. The roll lives in a GlobalShared `BlackMarketCore`,
the same on the server, the lobby's clients, the AFK place and the Game place, so the stock is never sent: every side
works it out. A release that changes the pool changes the roll for that window in the servers that have it: restart
every server onto such a release (`tools/phone/restart.py`).

**A weapon the player owns stays in its cocoon, marked OWNED.** The global stock cannot skip what each player owns, or
it would no longer be the same for everybody.

**The restock** (section 4) rolls the same way from a seed of the server's, **skipping every weapon the buyer owns**
(they paid for it: a roll of what they have would be Robux for nothing), and is saved as
`TProfile.BlackMarket = { Window, Seed }` (optional, nil for none, so adding it needs no wipe), so leaving and coming
back keeps it until its window ends. At the half hour the buyer goes back to the global stock with everybody.

## 4. Prices

- **Shards**: each weapon asks for shards of **two kinds**, always the same two for that weapon (a table in
  `BlackMarketCore`), so a player can save up for the one they want before it shows up. Legendary and Mythic weapons
  also ask for one or two boss shards (the T-Rex's, the Spider Queen's: `Chance = 0.5` a boss kill). Amounts from
  section 8. The lab's dissolve already turns a potion back into shards: that is a way to trade one kind for another,
  and stays.
- **Robux, any time**: each black-market-only weapon is one developer product, granted through `PurchasesService` (a
  retried receipt never grants twice). Its price is **never under its worth in Gems at the smallest Gem pack's rate**
  (2,500 Gems for 99 Robux, about 25 Gems a Robux: `ShopCore`), plus a premium for skipping the wait. **The Gems weapons
  have no Robux price here**: they already have one through the Gem packs, and a second would undercut them.
- **Robux, restock**: one product, a small price (to set with the user). Its button is hidden where
  `ShopService.IsRandomRestricted` is true or once the player owns every weapon in the pool; it shows each rarity's
  chance a cocoon (`BlackMarketCore.Odds`, worked out from the weights and the tier rule, never typed in by hand). Gate
  it as the paid spins and brews are gated (`SpinsController`, `MutationController`), and any Robux product that gives
  shards later falls under the same rule (a currency that can buy a roll counts as one).

## 5. The lair

A room of the lobby's world, built in Studio and saved with the Lobby place (Maps.md section 9's order: read it first),
**underground**: rock walls with crystals growing out of them in the monsters' colours, thick webs from wall to wall,
the stud style of the rest of the lobby. The AFK place copies the lobby's map and runs its code, so the lair goes in
both (`tools/studio_copy.py`).

- **In from the plaza**: a hole in the plaza's floor, its edge broken and webbed, with a prompt (drawn by
  `PromptController.Draw`, Style Custom). Pressed, the player goes down a silk thread (her boss intro hangs from one) in
  a cut, and stands in the lair.
- **In from the weapons screen**: a black-market-only weapon's slab reads BLACK MARKET (`WeaponsController/Parts`, as
  Daily and Free do) and its press closes the screens (`closeScreens`) and moves the body there the same way. A Gems
  weapon in a cocoon right now shows that on its slab too, with the same press.
- **The move is the server's** (`BlackMarketService.Visit`, as the PLAY button puts a body on a pad): guards (a
  character, not on a pad, not already there), `Player:RequestStreamAroundAsync` at the arrival point first (the lobby
  streams), then `PivotTo`.
- **Out**: the thread back up, a prompt by the arrival point, to the hole in the plaza.
- **The Spider Queen** is her boss model (`Models.Enemies.SpiderQueen`, copied from the Game place into the Lobby and
  AFK places) at a size that fills the lair's back wall (an event's set piece is at least twice an avatar). Her lobby
  clips are new, made on her rig (Animations.md, her set's notes in PlanBosses.md): a greeting when a player comes down,
  an offer (a foreleg brings a cocoon forward), a sale (a scythe foot slices the cocoon open), the restock spin, and an
  idle that never stands still and never turns on idle feet. Her sounds are her shipped cues (a creature keeps its own
  voice). She and the cocoons run only while a camera is near, as the SHOP's theatre does.
- **The cocoons**: six on threads across her web, each with its weapon showing through an opening in the silk, glowing
  in its rarity (the soft-glow cap: a PointLight peaks at 0.35). **On the half hour she spins the new ones** in front of
  everybody there: the old cocoons are pulled up into the dark, the new lowered and wrapped. A sale: she slices the
  cocoon, the weapon drops into its column of light, the armoury's `Paid` moment.
- Each cocoon's prompt opens the screen on that weapon.

## 6. The screen

The BLACK MARKET screen, opened by her prompt or a cocoon's, through `swapTo` (it joins `isPlayerScreenUp` and
`closeScreens`), one `GamepadController.Screen` call, built from the shared parts (`ScreenMotion`, `TabBar`, `Heading`,
`DetailParts`, `StatParts`), at the phone's shape too (UI.md, "Phones").

- **Tabs** (`TabBar`): **STOCK** (the six, each with its shard price, the player's shards of those kinds, BUY or
  OWNED) and **ALL** (every black-market-only weapon, each with its Robux button, in stock or not, like Grow a Garden's
  list).
- **The header**: the time to the next restock, counting down from the server's clock (real time on `os.clock()`, not
  `UiClock`), and the RESTOCK button with its odds, only for players allowed to buy it.
- **The camera** frames her web while the screen is up; the weapon picked is lit in its cocoon.
- A buy pressed while the last one's shards fly is asked at once (UI.md, "Levels bought").

## 7. Her own weapons

Each is a weapon like any other: it fits its tier and is a step up from that tier's lower weapons (Balance.md sections
1-3: a flare pistol is tier 1's whatever its score), does something no weapon of its tier or the holder's class does
(a new look on a mechanic already in is the same weapon), and runs `tools/lune/guns.luau`. `TGun.IsBlackMarket` keeps
it out of the Gems shop and the featured offers, as `IsDailyPrize` and `Bundle` do. Two to four at the start, more in
updates, each designed with the user before it is built.

First ideas only, her kind of thing, to be checked against PlanWeapons.md before any is picked:

- **Tier 1, Web Pistol**: a shot that leaves a web on the floor, holding monsters stuck in it for a moment (a hold,
  where the tier's other weapons only damage).
- **Tier 2, Venom Sprayer**: a short cone that poisons, the poison passing to monsters that touch a poisoned one.
- **Tier 3, Egg Launcher**: an egg sac that lands, then hatches spiderlings that fight for the shooter for a few
  seconds.
- **Tier 4, Scythe Thrower**: a spinning blade like her feet that cuts through a line of monsters and comes back.

## 8. Balance

The numbers follow Balance.md's method: a new section there, worked out in code, never in the reply.

- **What a run pays in shards**: the drop chances today are 3-5% a kill for the horde kinds (Basic, Fast, Exploding,
  Heavy, Slammer) and 50% a boss kill. Measure shards of each kind a run gives at waves 20, 40 and 60, for one and
  four players (`tools/lune/run.luau`, taught the drops if it does not count them yet).
- **The shard price** of a Gems weapon is set so earning it takes about as long as earning its Gems price, with a
  little less time as the reason to come down here: the black market is the other way to get weapons, never the cheap
  one.
- **The weights**: how often a Mythic shows up in some cocoon (with 6 cocoons and a weight of 6 in 100, about one
  restock in three, before the tier rule): a player who checks a few times a day should see one most days, never every
  time.
- **The restock's Robux price** and **each black-market-only weapon's** are set with the user.

## 9. In a match

The Game place works out the same roll. On a new window, when a cocoon holds a Legendary or Mythic this player does not
own, a toast says so (an offer nobody asked for is a toast, never a screen; nothing during a boss or an execution). A
run is often longer than 30 minutes: without it, a player in a run never sees a restock.

## 10. The code

- **`BlackMarketCore`** (GlobalShared Core): the pool, the roll, the window, the odds, each weapon's shard price.
  Makes no engine object at load (`tools/lune/sim.luau` loads the Cores bare).
- **`BlackMarketService`** (Lobby server, runs in the AFK place too): `Visit`, the shard buy, the restock's grant
  (called by `PurchasesService`), the black-market-only weapons' grants. The buy handler guards, one line each: a
  character, the profile's cache, the weapon `Enabled`, in this player's stock in the current window (or the one just
  ended, for 5 s, so a press at 29:59 is not lost), not owned, enough shards. Everything written through
  `DatabaseService.Update`, nothing saved on a grant.
- **`BlackMarketController`** (Lobby client): the lair (her clips, the cocoons, the spin), the screen, the cut down and
  up. A Game-place client piece for the toast.
- **Network**: the Lobby domain on the Meta network (`BlackMarket.Buy`, `BlackMarket.Visit`, `BlackMarket.Leave`); the
  personal restock rides `Profile.Sync`. The global stock is never sent.
- **Data**: `TGun.IsBlackMarket`; `TProfile.BlackMarket` (optional). Products in `EProducts`, made with
  `open_cloud_invoke` (skill `rbx-open-cloud-usage`).
- **Console** (Commands.md, server commands marked as cheats): `market` (prints the stock and the window), `market
  restock` (a free personal roll), `market window <offset>` (this server's stock as another window's), `market clear`
  (the personal roll taken off). `potions shards` (it was `potions energy`).
- **Docs once built**: Architecture.md (The lobby: The black market), Maps.md (a section for the lair), Balance.md (the
  black market), UI.md (the screen), Commands.md, CLAUDE.md's lobby list.

## 11. The order

1. ~~The rename to shards (section 2), the shard pictures, the Siege's word~~: done 2026-12-13.
2. `BlackMarketCore` and its numbers (sections 3, 4, 8), checked headless.
3. The lair in Studio, the hole and the thread (section 5), rendered offline before it is shown.
4. The Spider Queen in the Lobby and AFK places, her lobby clips, the cocoons and the spin.
5. The screen (section 6), its stories, `sweep.py`, the phone's shape.
6. `BlackMarketService`, the products, the weapons screen's slab and press, the match's toast.
7. Her first weapons (section 7), each designed with the user, one at a time.
