# The Black Market

Planned 2026-12-13 from the user's ask: another way to get weapons, sold by the Spider Queen in a lair under the lobby,
for the shards monsters drop instead of Gems, six weapons at a time restocked every 30 minutes, so there is always
something to wait for and something to miss (Grow a Garden's seed shop). Built through step 6 on 2026-12-14 (section 11
says what stands in for what, and what is still owed).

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

**The roll**: each cocoon picks a weapon of its tier (or any tier) by its rarity's weight: Uncommon 40, Rare 25, Epic
18, Legendary 11, Mythic 6. **The weight is each weapon's** (the user's, 2026-12-14): split among a rarity's weapons
instead, a tier's one Rare showed up more often than each of its two Uncommons. A black-market-only weapon is rolled by its own
rarity like any other, so with few of them each one is rare to see.

**The clock**: the window is `floor(server time / 1800)` (`Workspace:GetServerTimeNow()`, the same on every side), the
roll a small xorshift of the Core's own (not `Random.new`: lune's
`Random` is a stand-in, and the Core's own numbers let `tools/lune/blackmarket.luau` roll exactly the game's stock)
seeded from the window number and a constant. The roll lives in a GlobalShared `BlackMarketCore`,
the same on the server, the lobby's clients, the AFK place and the Game place, so the stock is never sent: every side
works it out. A release that changes the pool changes the roll for that window in the servers that have it: restart
every server onto such a release (`tools/phone/restart.py`).

**Guaranteed rarities** (the user's, 2026-12-14): everybody's stock holds a Mythic at least every 4 hours and a
Legendary every 2 (`BlackMarketCore.GUARANTEED`, Balance.md section 16), and the screen's header counts down to the latest
stock each is sure to be in ("GUARANTEED MYTHIC IN 2:41:07   LEGENDARY IN 12:34"), never to the next one the roll
brings, which would spoil the half hour's surprise: any stock before then may hold one by chance, and the countdown
starts again from it. A restock has no guarantee.

**A weapon the player owns stays in its cocoon, marked OWNED.** The global stock cannot skip what each player owns, or
it would no longer be the same for everybody.

**The restock** (section 4) rolls the same way from a seed of the server's, **skipping every weapon the buyer owns**
(they paid for it: a roll of what they have would be Robux for nothing), and is saved as
`TProfile.BlackMarket = { Window, Stock }` (optional, nil for none, so adding it needs no wipe), so leaving and coming
back keeps it until its window ends. **The six Names are kept, not the seed**: a roll from the seed skips what the
buyer owns, so buying one of the six would roll the other five again. At the half hour the buyer goes back to the global stock with everybody.

## 4. Prices

- **Shards**: each weapon asks for shards of **two kinds**, always the same two for that weapon (a table in
  `BlackMarketCore`), so a player can save up for the one they want before it shows up. Legendary and Mythic weapons
  also ask for their boss's shards (the T-Rex's for tiers 1-2, the Spider Queen's for 3-4: `Chance = 0.5` a boss
  kill), by the same time rule as the rest: 2 to 5 T-Rex shards, 15 to 30 of the Spider Queen's, not one or two (a
  single boss shard would be the cheap part of a 26,000-Gem weapon). Amounts from section 8. The lab's dissolve already turns a potion back into shards: that is a way to trade one kind for another,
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
**under the station**: rock walls with crystals growing out of them in the monsters' colours, thick webs from wall to
wall, the stud style of the rest of the lobby. The lobby has no ground: the plaza is a 1-stud slab with nothing under
it down to the planet, so the room hangs under the plaza's east half (about x -84 to -20, z -43 to 17, y -40 to -2),
the same in both places, its outside one more of the hull's lower blocks (`Assets/models/Lobby/BlackMarket/preview/
where_lobby_under.png`). In the AFK world the drop bays run along both sides of the plaza: the room stays between them.
The AFK place copies the lobby's map and runs its code, so the lair goes in both (`tools/studio_copy.py`).

**Where the way in is** (the user's, 2026-12-14: the plaza's corners and a hole in its floor "not very good", "in a
corner like hidden"): **a cave mouth in a wall, web spilling out of it**, the same piece in both places, on the same
kind of wall (the dark studded block 9.2 high). **Big enough for her to crawl out of** (the user's: a crack was "too
tiny for something like the spider queen"): her model at rest is 24.2 long, 16.6 high and 22 wide (her body,
`CollisionSize`, 14 by 9 by 14), so the opening is as wide as the place allows and about 18 high, rising above the
block it is cut into, framed in rock: she comes through with her legs folded in. **It never covers a neighbour's
glow** (the user's: a first mock-up 20 wide ran over the LEADERBOARDS pillar's green strips): in the lobby it fills
only the gap between that pillar (x -35.24; its strips end at -38.5) and the range's porch (x -21.07), so it stands
x -35.1 to -21.2, 13.9 wide, and the planter in front of the pillar stays. Mock-ups with her at true size:
`Assets/models/Lobby/BlackMarket/preview/mouth2_*.png` (the lobby), `mouth_afk_*.png` (the AFK world).

- **Lobby**: the dead-end recess between LEADERBOARDS and the range's porch (off every lane), in the north face of
  the block under the tree (z -61.17), x -35.1 to -21.2.
- **AFK world**: that recess holds Pad2's drop bay, so the far south corner of the lawn by the AFK sign, in the lawn's
  south wall (z -40), about x -165 to -142. The AFK map is rebuilt from the lobby's copy
  on every build (Maps.md 10): the mouth goes in through `tools/afk/layout.py`, never by hand.

Renders with the spots marked (before the size): `Assets/models/Lobby/BlackMarket/preview/crack_*.png`.

- **In from the cave mouth**: a prompt at the mouth (drawn by `PromptController.Draw`, Style Custom). Pressed, the camera
  goes into the mouth in a cut and the player stands in the lair. No hole in any floor: the plaza's floor is one mesh
  and anything cut in it opens onto the planet.
- **In from the weapons screen**: a black-market-only weapon's slab reads BLACK MARKET (`WeaponsController/Parts`, as
  Daily and Free do) and its press closes the screens (`closeScreens`) and moves the body there the same way. A Gems
  weapon in a cocoon right now shows that on its slab too, with the same press.
- **The move is the server's** (`BlackMarketService.Visit`, as the PLAY button puts a body on a pad): guards (a
  character, not on a pad, not already there), `Player:RequestStreamAroundAsync` at the arrival point first (the lobby
  streams), then `PivotTo`.
- **Out**: a prompt by the arrival point, in a cut, back to in front of the mouth the player came in by.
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
  Slammer, Sarcophagus Guard; the Heavy is switched off, so no price asks for it) and 50% a boss kill. Measure shards of each kind a run gives at waves 20, 40 and 60, for one and
  four players (`tools/lune/run.luau`, taught the drops if it does not count them yet).
- **The shard price** of a Gems weapon is set so earning it takes about as long as earning its Gems price, with a
  little less time as the reason to come down here: the black market is the other way to get weapons, never the cheap
  one.
- **The weights**: how often a Mythic shows up in some cocoon (with 6 cocoons and a weight of 6 in 100, about one
  restock in three, before the tier rule): a player who checks a few times a day should see one most days, never every
  time.
- **The restock's Robux price** and **each black-market-only weapon's** are set with the user.

**Done 2026-12-14** (Balance.md section 16 has the tables): `run.luau` counts each kind's shards a player gets; a
price is each kind's Gems price times the shards it pays a Gem (a party of two to wave 40) times 0.85; the weights
above, each weapon weighed by its rarity, give a Mythic in about one stock in four (seen on 62% of days by a player
who looks 3 times a day), and each weapon shows up less often the rarer it is (an Uncommon in 42% of windows, a Mythic
in 7%). **Checked against Grow a Garden 1 and 2 and kept** (the user's, 2026-12-14): their shops restock every 5
minutes, each item on its own chance, with tiers above Mythic seen about once a day and prices from 1 to 90 million;
ours stays six cocoons a half hour, each Mythic about every 6.5 hours, nothing above it.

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
2. ~~`BlackMarketCore` and its numbers (sections 3, 4, 8), checked headless~~: done 2026-12-14
   (`src/Global/Shared/Core/BlackMarketCore.luau`, `tools/lune/blackmarket.luau`, `TGun.IsBlackMarket` and
   `TProfile.BlackMarket` typed; nothing reads them in the game yet).
3. ~~The cave and its mouth (section 5)~~: round 3 on 2026-12-14 (`tools/lobby/black_market.py plan` / `push`,
   Maps.md section 17; rendered in ror, pushed, audited and saved in the Lobby; the AFK place is owed).
4. ~~The Spider Queen in both places, the cocoons and the spin~~: done 2026-12-14 with her MATCH clips standing in
   (`BlackMarketController/Lair`); **her lobby clips are still owed** (below).
5. ~~The screen (section 6), its story, `sweep.py`~~: done 2026-12-14 (`BlackMarketController/Screen`,
   `tools/uimatt/BlackMarket.story.luau`, renders in `Assets/ui/blackmarket/preview`); **the phone's shape not yet
   tried in the hand**; the ALL page since 2026-12-15.
6. ~~`BlackMarketService`, the weapons screen's slab and press, the match's toast~~: done 2026-12-14.
7. Her first weapons (section 7), each designed with the user, one at a time.

**Changed on 2026-12-15** (the user's, over what the sections above say):

- **Shards are seven types, not one an enemy** ("if we add like 80 more enemies we would have 80 new shards and a lot more
  potions"): BASIC, FAST, EXPLOSIVE, HEAVY, ARMORED, MAGIC and BOSS (`Data/Shards`), so there are 21 potions however many
  enemies there are. MAGIC took the Spider Queen's place and its six potions their own names (Healing Hex, Quick Spell,
  Rune Armor, Hex Bomb, Blood Magic, Archmage). **Shards saved by enemy name are not carried over** (no migrations before
  release): `potions shards` gives some back.
- **The Epic, Legendary and Mythic weapons Gems sold are sold only here**: 12 of them, so section 7's "her own weapons" are
  no longer what the ALL page waits for. Gems keep the Uncommons and Rares, which hang in the cocoons too.
- **The ALL page and Robux at any time are built** (Balance.md section 16 for the prices), opened from the weapons screen
  anywhere as well. It replaces section 4's floor (a Robux price never under the Gems worth): Gems no longer buy them.
- **Its name is WEB OF FORTUNE** on every screen, with a sign and an emblem of its own (UI.md), and in the products'
  words on Roblox.
- **The Freeze Ray is off until Christmas**: `Enabled = true` had been left in its file.

**As built, where it differs from the sections above** (2026-12-14):

- **A cave on the plaza's floor, no teleport, no stairs** (the user's, 2026-12-14, three rounds in one day: of the
  first build's cut and move, "I don't like the tp"; of the stairs built next, "it would be better to make the black
  market just a cave without stairs, so its an entrance and there is already the spider"; of that cave, "its too
  tiny ... take the entire corner and have a bigger entrance, one that the actual spider can get in"). The mouth
  stands across the plaza's corner between the two buildings' walls (15 wide, 18 high: her body is 14 wide) and the cavern is straight behind it. Nothing moves a body: `Visit`, `Leave`, `Went` and the cut are gone.
- **Mist in the door** (the user's: "mist ... in the door that dissipates when the player enters, just to still have
  the surprise"): each client hangs it for itself (`BlackMarketController/Mist`: one dark sheet behind fog, so nobody
  sees her from the plaza), blown apart as its own body walks in, back once it is well away (`LairCore.IsMistClear`).
- **The screen opens by zone, never by a prompt** (the user's, same day: "the ui should appear while being in the
  zone, not by a prompt"): while the body is in the cave past its door the screen is up, a beat after it came in (the
  mist parts and she looks the newcomer over first), and it shuts as the body leaves (`LairCore.IsInZone`). There is
  no prompt anywhere in the market. The camera stays the player's (a screen that comes by itself may not take it),
  the cocoon a body walks up to is the card picked, EXIT shuts it until the body has left the zone and come back,
  and it never takes the place of a screen the player opened.
- **The network** is `BlackMarket.Buy` from the client and `Sync`, `Bought`, `Sold` and `Stocked` to it. The personal
  restock rides `BlackMarket.Sync`, an event of its own, not `Profile.Sync` (whose four numbers every HUD reads): it
  also carries the console's window offset and whether a restock is offered.
- **A big cavern, the door smaller than the room** (the user's, the same day, of a cave fitted into the gap the
  neighbours left: "stop this of making it tiny ... bigger and spacious without something to bother the player
  between him and the spider, like the stairs or now a wall"; then, of a 58 by 38 box: "too square ... like sorta a
  dome ... the spider in the center looking directly at the entrance and the space from the left and right is the
  exact same"; then: higher, a wider way into the dome, the dome "more larger to the back"): a corridor 19.6 wide
  and 24 high at its crown straight in from the door to a round dome 56 across and 37 high, she 10 studs behind
  its middle with the open floor in front of her. Five scenery pillars were taken out of the lobby for it (Maps.md
  17).
- **Owed: the AFK world's cavern.** Its walls bound another shape, so it needs its own layout; until then nothing of
  the market is drawn there (`LairCore.IS_BUILT`) and its place still holds round 2's stairs.
- **Everything that moves in the lair is drawn by each client** at `LairCore`'s places (the Queen, the cocoons, the
  prompts): the place holds only the rock, the crystals and the still webs, so nothing is found by a part the lobby
  might not have streamed.
- **A cocoon is a net of fine glowing thread round its weapon** (the user's pick for silk, VFX.md 43: thread, never
  rods or bands), one mesh a cocoon since 2026-12-15 (`tools/lobby/cocoon_net.py`).
- **A sale**: she hauls the cocoon in hand over hand (`ExecuteReel`), crosses her blades through it (`ScytheCross`,
  its Impact marker the cut), the silk bursts (`spiderFx.Snap`), the weapon rises in its rarity's light and flies to
  its buyer; the cards stand aside for it and OWNED is stamped as it lands. A sale to somebody else shakes that
  cocoon for everybody whose stock holds the same weapon. **A restock**: `ExecuteWeb`, the old cocoons reeled up
  into the dark, the new dropped on their threads from her spit. **A body come down**: `ExecuteStalk`.

**Owed** (2026-12-14):

- **Her own look** (the user's, 2026-12-15: "different colors and aesthetic, maybe some shards here and there in its
  body to represent that she needs shards to live"): round 1 is built and rendered offline (Textures.md section 4,
  "The same boss as another character"; `Assets/models/Bosses/Spider/preview/market/`): pearl chitin (the user's pick over a
  darker slate, which the cave's rock swallowed), gold shards down her spine, as a crown and on her knee spikes, the
  seven shards she was paid packed in her ribs. Liked ("I like it", then "paler and gold"), uploaded and in the
  Lobby place as `Models.Enemies.SpiderQueenMarket` (2026-12-15), which `Lair` clones; not seen in a playtest yet. Make her lobby clips on this body once it is picked.
- **Her lobby clips** (section 5: a greeting, an offer, the sale, the restock spin, an idle of her own), made on her
  rig through Animations.md 19's chain. The four stand-ins are named in `Lair.luau`'s `buildQueen`. Section 12 (the show) lists the set they become.
- **The restock's product's icon**: the product is made (2026-12-14, 39 Robux, `EProducts.MarketRestock`
  3746040718) with Roblox's default icon: `Assets/ui/store/market_restock.png` (`make.py`) is drawn, but its folder
  was not approved for MCP uploads. Once it is, PATCH it on as `imageFile`.
- **An Uncommon or Rare in a cocoon right now showing that on its weapons-screen slab** (section 5): the slab is the Gems
  price, and where a second way stands on that panel is a layout to pick with the user. (The 12 say IN STOCK on ALL.)
- **The 12 weapons' products' icons**: the products are made (2026-12-15, `EProducts.Market...`, their prices read back
  from Roblox) with Roblox's default icon, as the restock's. No purchase has been tried yet.
- **Sounds**: every cue is one of her shipped match cues or the UI's (`Lair.luau`'s `sound` calls): a listening
  round is owed (the mist parting plays her `Whoosh`). **The show's sale and restock** were read by probes in round
  1 and not again since the cave moved.
- **The phone's shape** for the screen (`phone_measure.py`, `phone_frame.py`), and the controller's path through the
  cards (one `GamepadController.Screen` call is in; not played on a pad).

## 12. The show (proposed 2026-12-15, not built)

From the user's ask on 2026-12-15: she takes the player herself with a web, holds them while they choose, spins the new
stock out on a wheel, talks, and sends them back out one way after a buy and another way without. **It is for clips**:
from the plaza, a player in front of the misted door snatched by a thread out of nothing; from inside, the snatch seen
by the one taken; and a voice nobody expects. For this room it replaces section 11's "nothing moves a body" and "the
camera stays the player's". It keeps what that round was about: no cut and no teleport, every move seen in one shot,
in the lobby's own world. **A visit is snatch, choose, out: nobody walks free in the lair.**

The user's answers (2026-12-15): the snatch is seen in the open, not in the mist; two snatches, the first meeting and
one for a player who knows what is coming; only the player's own body is ever seen inside; both ways out end on the
plaza; the wheel stands behind her and she stops it; her first line is "Well, well... what crawled into my web?".

### The snatch

- **It happens in front of the mist, in the open**: what sets it off is the body walking into the strip of the recess
  just in front of the door (about 6 studs deep, the door's width), so it is taken in full view of the plaza, never
  inside the mist where nobody would see it. Only the thread comes out of the mist. The recess is a dead end nobody
  crosses by chance, so walking up to the door is the choice to go in. The mist no longer parts for a walking body
  (`MIST_CLEAR`): it parts only for the body being reeled through it.
- **The first meeting** (about 3 s, once a player, `TProfile.MarketMet`): two eyes light deep in the mist with a hiss, a
  single thread reaches out and taps the player on the shoulder, the body turns, startled, and the thread snaps round
  its chest and yanks it off its feet, flailing, through the mist into her forelegs. Her laugh is heard on the plaza.
  As the body lands in her legs: "Well, well... what crawled into my web?", then the rest of the meeting (her voice,
  below).
- **The one who knows** (about 1.5 s, every visit after): the body sees it coming and plays along, one of a few
  takes at random so clips differ (a shrug, arms held out, a little hop into the thread); the thread takes it and
  reels it in smoothly. A short line, or none.
- **The one taken sees it from behind their own body**: the camera is dragged after it through the mist (a scene
  camera on `cameraPath`) and settles on the held view. No cut.
- **Not too long, but not rushed**: a player comes in about once a stock, so a snatch of a couple of seconds and a
  wheel of about 7 s is a show, not a wait. After the first time, a press hurries the wheel.
- **Never taken** on a pad, in a bay's launch, or while a lobby show holds the player: then nothing happens at the door
  (the mist is solid: nobody walks in).

### Held

- **Only the player's own body is ever in the lair, on their own screen.** Every other player who is inside is drawn
  nowhere: from the plaza you see them taken into the mist and see them come back out, and inside you are alone with
  her. Each player's visit is their own, as their stock already can be.
- **The real body is parked and a copy is drawn**, the drop pods' way (`PodController/Riders`: a copy with its root
  held, its clip on its own clock): the server anchors the real body out of sight behind the mist and every client
  hides it (the body and `wornLooks.Parts`); the player's own client draws the copy in her legs, and the plaza's
  clients draw it only for the snatch and the way out. Letting go puts the real body where the copy lands, outside.
- **The head turns to the cocoon as it is picked** (the copy's Neck `Transform`, eased, a beat behind the pick).
- **The stick picks** (the body cannot walk, so the stick and A / D move between cocoons; the cards still take a
  tap); **Jump or EXIT leaves**; the mouse or right stick turns the view a little round its rest. The view is third
  person, the player's head and shoulder in the near corner, the cocoons and her face beyond (a mounted view shows
  the character), framed at the phone's shape above the cards.
- **Her moves while holding**: an idle that rocks the body a little and taps a leg, the offer (a foreleg lifts the
  picked cocoon toward the player), the cut in front of them; the weapon flies into the copy's hands, which hold it up.

### New stock: the wheel behind her

- **The wheel stands behind her and she is the one who stops it**: the emblem (`EIcons.WebOfFortune`) at full size, a
  round web on a rim of rock, the gaps between its threads painted in the rarity colours, each colour's share its true
  chance (`BlackMarketCore.Odds`). She slaps it spinning with a hind leg and, as it slows, reaches back and sets the
  tip of a scythe foot against its rim: **her blade is the pointer**, so the outcome is seen to be hers, a dealer at
  her own table.
- **Why behind and not under her**: standing up it faces the door, so it reads from the held view, from the door and
  in every clip; laid on the floor it is a thin line to a standing camera. And she stopping it gives her a part in
  every roll.
- **Its size**: her body (22 wide, 16.6 high) covers its middle, so the wheel is big enough that its top half rises
  behind her like a fan, the pointer at its top. The dome's back wall is 18 studs behind her and curves in overhead, so
  the wheel leans back with the dome; its size and lean are set from renders from the door and from the held view
  before anything is built.
- **When it plays**: right after the snatch, the first time a player comes in during a stock they have not seen
  (`TProfile.MarketSeen`, the last window shown to them, optional so no wipe); for a player inside at the half hour;
  after a paid restock.
- **How**: the old cocoons reeled up into the dark (`ExecuteWeb`, as today), then for each cocoon one spin that she
  stops on the rarity that cocoon holds (the roll is already made: the wheel shows it), then she spits a thread and the
  cocoon drops on it, lit in its colour. **The lowest rarity first, the best last.** The first spin quick (0.6 s), the
  last slow (2 s): about 7 s in all.
- **The wheel is honest**: her blade stops it on what the roll holds and never lets it creep past a Mythic to stop one
  notch on (a staged near miss). The paid restock is a paid random item (`ShopService.IsRandomRestricted`), and a
  wheel that teases is what that rule is about.

### Her voice

- **ElevenLabs, a voice designed for her** (`text_to_voice`), never a clone of a real person; picked in a listening
  round like any sound (Sounds.md). A grand old shopkeeper, amused, a little hungry, who lives on shards (they are
  packed in her ribs), in place of "ara ara" (an anime meme read as flirty, in a game for kids whose look is not anime).
- **Her first line is picked** (the user's, 2026-12-15): "Well, well... what crawled into my web?"
- **The rest, first drafts for the round**:
  - The first meeting goes on (once, a press skips it): "Don't squirm, little one. I don't eat customers. Usually." /
    "Bring me shards, and I'll give you steel."
  - Coming back (one visit in three, from a few): "Back again?" / "I heard you coming." / "Hungry eyes today."
  - New stock: "Fresh silk. Fresh steel."
  - A Legendary or Mythic picked: "Ooh. Good taste."
  - Not enough shards: "Not enough shards, darling. I can smell it."
  - A sale (a few): "Pleasure doing business."
  - Out with nothing (a few): "Window shopping? In MY web?"
  - A paid restock: "Again? Greedy. I like that."
- **Every line has a caption** (a bubble by her head in the house look): many kids play muted, and not everybody reads
  English by ear.
- **Her mouth moves with the words**: the chelicerae and fangs follow the line's loudness (measured offline, a table
  beside each line), under her shipped growls, never over the words.
- **Only the snatch's laugh and the way-out lines are heard on the plaza** (spatial, from the mist); the rest only
  inside.

### Out: both ways end on the plaza

- **Without buying**: she weighs the player, sighs, and flings them back out through the mist: the copy tumbles out
  onto the plaza on a set arc to a fixed landing in front of the door (on the plaza's slab, never near its edge), rolls
  and gets up, and the real body is set there.
- **After a buy** (anything this visit, for shards or Robux): she sends them out on a thread, a slide down a line of
  silk out of the mist to land on their feet in front of the door, the new weapon held up, the thread let go behind
  them. From the plaza that is somebody coming out of the mist showing off what they got.
- **The two read apart at a glance from outside**: a tumble for the one who bought nothing, a landing with a weapon for
  the one who did.
- **A player who leaves the game or resets while held** is set down on the plaza in front of the door by the server.

### The pieces

- **Her clips**, in place of the four stand-ins (`Lair.luau`'s `buildQueen`): the two snatches (the tap and yank, the
  plain reel), the hold idle, the offer, the cut while holding, the wheel's slap and stop, the spit of a new cocoon,
  the fling, the slide out; her mouth is driven, not keyed.
- **The player's copy clips** (R6, Animations.md 55): startled and yanked, the knowing takes (shrug, arms out, hop),
  held (a little squirm), the weapon held up, the tumble and getting up, the slide and landing.
- **The wheel**, built with the cave (`tools/lobby/black_market.py`, Maps.md 17; its spinning web drawn by each client),
  and `LairCore` with it (the snatch strip, the wheel's place, the landings).
- **Server**: `BlackMarketService` takes the body (a character, not on a pad, in the strip by the server's own read of
  its position), parks it, lets it go on the plaza; `TProfile.MarketSeen` and `MarketMet` (optional).
- **Network** (Meta, Lobby): `Grab` (who, which snatch) and `Let` (who, Fling or Slide) to the clients near; `Leave`
  from the client.
- **Sounds**: the thread's snap, the reel, the tumble and the landing on the plaza, the slide, the wheel's ticks and her
  blade on its rim.
- **The AFK world** gets the show once its cavern is built (section 11).

### Open with the user

1. The wheel behind her as a fan over her back: its size and lean, from renders.
2. Her voice's take, in a listening round.
