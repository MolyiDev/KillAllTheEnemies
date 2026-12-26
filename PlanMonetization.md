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
| Never paid | no Robux purchase | the Starter Pack (built 2026-12-21: 99 R$, an AK-47, the Mini GOOBER, 6,000 Gems, 3 spins, 3 brews and an outfit slot: the tutorial gives a tier 1 gun (the Revolver since 2026-12-26), so the one it held was worth nothing by then; the lobby's badge, 5 days from the first lobby after their first match); the cheapest revive; nothing else unasked |
| Paid once | one purchase | a bundle a day on the lobby's badge once the Starter Pack is held or over (built 2026-12-21: Architecture.md, "The Starter Pack's five days"); a second, better-value pack a few days later; the revive at its normal price |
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

- **A mythic chest** for the "one more chest" offer: a new model, bigger than the others, with heavy
  effects, animations and sounds of its own, "so it feels extremely good". It starts from the Legendary Chest's kit
  (`Assets/models/Events/LegendaryChest`). A chest with random contents bought with Robux, or with Gems that Robux can
  buy, is a paid random item: behind PolicyService (section 4). **Its place is the trader robot's back (section 8).**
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

## 8. The trader robot at the rest (the user's, 2026-12-17 and 18)

A robot comes down from space at the rest after a boss, sets up a stall while the squad decides whether to extract,
and leaves with the pods. A player who stays gets to spend the run's Gold on power for the next boss. On its back, a
flying mythic chest for Robux. The reference is SAMM's shop between waves (`samm/shop.mp4`); the user: "it should have
an animation like that, the robot gets the things in the shop, but obviously in our style, also a section to be able
to sell the relics".

**What SAMM's clip shows** (read frame by frame, 2026-12-18):

- The boss dies and the shop opens at once with a 90 s countdown on top, GO TO SHOP and SKIP SHOP (a vote).
- The stall **builds itself piece by piece** in a few seconds: pallets, crates, a plank laid across them as a counter,
  then the goods popping onto it one by one with a sparkle. Its keeper sits on a tank behind it.
- Each item stands on the counter in the world with its price floating over it (`$585`, `x2` for the stock). Walking
  up shows E BUY with its name, and a card with what it does and how many are left.
- Bought, a card slides in at the bottom with its name and what it does, and the money counter drops.
- **Selling** is a place of its own: a bin under a SELL sign with a ring on the floor. Standing in it opens the squad
  panel, where a click on one of your items sells it for half its price (`$585` bought, `$292` sold).

**Ours:**

- **Arrival, in our style:** it comes down from the sky on its thruster, braking as the pods do (memory: event
  machines share the pod's tech), and stops a short walk from the squad. Then the robot builds its stall the way SAMM's builds itself,
  except here we see who does it. It unfolds the counter, takes each item out of its body or its crates and puts it on
  the counter, and each price comes on as the item is set down. Each move is its own animated beat, never a pop. Model
  in Blockbench, painted in pixels at 8 a stud; clips and sounds made by their methods (Animations.md, Sounds.md 8),
  shown as films before any of it is wired.
- **The robot** (the user's, on the concepts, 2026-12-18; `Assets/models/TraderRobot/concepts/`): a giant butler, about
  two and a half avatars from its waist to its cap, in a navy tuxedo of armour plates with a white shirt front and a
  gold bow tie, a square white head with a screen face and cyan eyes, a small navy cap (round 3's `horseshoe/gemini_1`,
  its shirt front plain, no lines). White-grey hands, the white of its arm joints, four digits (three fingers and a
  thumb), every fingertip gold. Model sheets of it and of every piece below: `concepts/round4/`, for the user to build. **No legs, no tail: it hovers on a blue fire thruster under the
  tuxedo**, so it is plainly a machine. Floating with nothing under it, or on a tail, is how the monsters fly, and the
  line is drawn there. Without legs it is easier to animate too.
- **The robot is GOOBER** (the user's, 2026-12-18; PlanTutorial.md section 1): the station's AI in its body, the voice
  and face that guide the player from the tutorial's first scene. The new player meets it in the station, beside the
  commander, and sees it stay behind when they drop: it is built to serve and to trade, not to fight, and somebody has
  to fly the pods. **Its coming down at the rest is the payoff**: the first safe moment after a boss, GOOBER in person
  with goods for the squad. So the shop has a character players already know instead of a stranger.
  - **Its screen face is GOOBER's face sheet**, made once for both (worried, scared, glad, alarmed, sad, determined,
    thinking, neutral; blinks and a mouth that moves with its machine voice). At the stall: glad at a buy, sad at a
    sale, its eyes wide at a mythic chest bought. A mood changes on what a player does, never fidgeting.
  - It speaks at the stall as it does everywhere: a short line as a subtitle in its machine voice, never a paragraph.
- **How it is built and how its face changes** (the user's go, 2026-12-18, from the research below; nothing built or
  measured yet):
  - **Rigid parts on Motor6Ds, not one skinned mesh**: it is plates, a box head and jointed digits, nothing bends,
    as the drop pod (`dropPodRig`) and R6 are built. The head is one part like the others, so the screen follows every
    clip with no script. Skinned, a SurfaceGui or a Decal likely draws where the part sits and not where its bone has
    moved it (not tested), the screen would need placing from the head bone every frame, and a write on a skinned mesh
    rebuilds its cluster (performance/17). Skinning pays for 255 bodies drawn together; there is one robot. Its clips
    are KeyframeSequences posed by part name, as R6's are.
  - **The face is one sheet of cells**, every face of the face sheet and a blink frame in a grid on one image, the
    screen pointed at a cell: swapping one image for another can show nothing while the new one loads the first time.
    The crystals do the same (`meteorPieces.stepShine` steps a Texture's `OffsetStudsV`, written on a change).
  - **Drawn by a SurfaceGui on the screen's face**: an ImageLabel picking its cell by `ImageRectOffset` and
    `ImageRectSize`, `ResampleMode = Pixelated`, the SurfaceGui at `LightInfluence = 0` and `Brightness` above 1 so the
    cyan glows as a screen does. A Texture (the crystals' way) is shaded by the world's light and has nothing to glow.
    At 8 a stud a screen about 3 studs wide is about 24 by 18 pixels, the whole sheet about 96 by 72; each cell kept a
    pixel or two apart, or the blur seen from far takes in its neighbour.
  - **Changed in three layers, none at 60 Hz, each writing only when the cell changes**: the mood keyed in the clip
    itself, a `Face` marker whose value is the mood (`Glad` the frame an item is set down), heard through
    `AnimationTrack:GetMarkerReachedSignal("Face")`; the blink on its own clock every 3 to 5 s over whatever mood is up;
    the mouth stepping 8 to 12 times a second while its voice plays, from the line's timing or its loudness. The same
    sheet and code are GOOBER's face in the tutorial.
  - **Left out:** the head mesh's own texture swapped (`TextureID` cannot be sampled `Pixelated`, a SurfaceAppearance
    write on a skinned mesh rebuilds its cluster); a face drawn live on an EditableImage (never `Pixelated`, and its
    memory budget); eyes as pieces moved by bones (the faces change shape, ^ ^, o o, coins for SOLD, not just place).
  - Before it ships: the screen's writes counted with `performance/scripts/fastcluster-probe.luau`.
  - **Made 2026-12-18, not uploaded or wired** (`Assets/models/TraderRobot/face/README.md`): the sheet of 15 moods
    (the eight, the stall's Wink, Sold and Wow, and the tutorial's Surprised, Confused, Tender and Scanning) in four
    layers (brows; eyes open, half and shut; a mouth family a mood; extras), a red page for the alarm, a glow sheet,
    and `src/Global/Client/UI/GooberFace` (its `Clock`, a pure function of the state and the time, and the drawing,
    written on change), filmed on the model and in the radio. **The signs** (the user's, 2026-12-18): "!", "?", the
    thinking dots, a coin, a star and a check float beside the head as sixteen pixel cubes that fly from one shape into
    the next (`GooberFace/Signs`), so the screen keeps only the face.
- **The Mythic Chest comes from below, not from the robot** (the user's): the robot comes from the sky with goods
  (heaven, and someone from the player's own company), the chest stands for the enemies. A hole opens in the floor
  as if from hell and the chest flies up out of it on its own wings, beating, like a living thing. It is never held by
  the robot or carried on it.
- **The layout** (the user's, round 3): a horseshoe of the three stands opening to the front, the robot hovering at its
  back behind the main counter. The chest right behind the robot, facing the other way, its contrary. The shredder
  on the opposite side from the robot, out past the horseshoe's opening, a little far, as SAMM's sell bin stands apart.
- **What it sells, for run Gold only**, on three stands, as SAMM has a counter of six in the middle and little stands
  at its sides (the user: five things are not enough, and several players shop at once):
  - **Relics**, six on the main counter, at prices worked out from their rarity and run cost
    (`tools/lune/relics.luau`, run again).
  - **Upgrade cards** on a stand of their own: the upgrade pod's cards (damage, fire rate and the rest, by rarity), for
    the rest of the run. Measured against the pod's hands (`tools/lune/run.luau`) so the shop adds to them without
    making the pod a lesser gift.
  - **One-use abilities** on the other stand, each in a vase as the upgrades are (the user's, 2026-12-18, so the two
    side stands are one model; each the ability's whole icon scene filling the glass, 2026-12-18, Models.md 119, rendered only, not exported or uploaded): any class's ability, ultimates left out for now, cast once from one new hotbar slot holding a
    few charges. Every ability works without its class's body (the user: the Witch's broom can come out on any body),
    so the stock can be any of them. A taste of another class is also the best ad for its bundle. The slot needs a key,
    a gamepad button and a phone button clear of the thumbstick and the fire button.
  - Every player sees the same stock and buys their own copies. An item's stock counts per player, so nobody takes
    another player's pick.
- **The potion table** (in the game since 2026-12-22, played in a solo playtest; its throw, landing and drink have no sounds of
  their own yet: `Assets/models/TraderRobot/PotionTable/`): a low round
  table in the middle of the horseshoe, four potions, **free, one a player a visit**, drunk there, gone as GOOBER lands
  again, on top of the lobby's. All Common, none of Boss shards, the four of one visit equally strong (all common + rarer
  types, or all rarer + rarer). At Stock's end GOOBER tosses them one by
  one (`treat.py`): **each stands on his open palm, never hung from his fingers, and lands softly** (the user's: the first
  take pinned two to a pinch and dropped them at full speed). It is a THROW, one arc under gravity with one tumble, under
  a second in the air, and the pad's light catches it over its last 2.2 studs only (braked over a whole second it "floated
  linearly"); the four are out of the jacket and thrown at the side stands' pace. **It is one clip with Stock** (`treat.py`,
  8.1 s, its arms on `anim/axle`, to replace the uploaded one for both GOOBERs: `axle_stock` into `axle_clips.py` and
  `stock`'s body into `echo_clips.py`, then `axle_clips.py json`, `clips_to_rbxm.luau`, Stock out of `ids.json`'s "Robot",
  `upload_clips.py --go`, `game_clips.py`; his arm sound cut again, `Assets/sounds/Review/Stall/ship.py arms`, ARM_TAKE 3): as a clip of its own, cut in, it snapped, since nothing in Stock's end had
  sent the hands to the lapels (the user saw it). As the left hand throws, the right is already on its way in and the body
  unwinds. `clear.py` measures what it passes (a hand that follows its bottle up brushes it: it peels off outward).
  The bottles are `ReplicatedStorage.Models.Potions` (in the Game place since 2026-12-22, sizes in
  `Assets/models/Potions/export/manifest.json`), each scaled evenly to fit 2.1 wide and 2.4 tall. The table's own upload:
  read its `SurfaceAppearance.TexturePack` back (`Assets/models/UPLOAD_ROUND5.md`: rate limited, it looks right in Studio and
  not live).
  **The counters stand apart so one BUY never reaches two**: the side stands at (+-20.75, -2) turned to 75 degrees, the
  table at z -6.75 (`table.py`'s STAND, TABLE_Z), `REACH` 8 -> 5.5: every two counters' goods are over 11.3 apart. Fossil
  Dig's own `stall.json` moves with them.
- **The dice** (the user's, 2026-12-18): a reroll of the relic counter, for run Gold. Saving Gold for one big shop is
  fine without it: Gold kept back is a gun step skipped (Balance.md 9, the steps as spikes), the stock per item caps
  what a stall sells, and six copies of a relic never pass 1.6 times the waves or twice the boss (Balance.md 19). An
  unlimited dice takes that cap off: a hoard, or Gold bought with Robux ($1,000 67 R$, $99,999 367 R$), would reroll
  until the best relic is up, again and again. So:
  - **Its price climbs in a rest** (about twice each roll) and starts again at the next one: the first roll tempts, the
    fourth costs more than what it might find.
  - **A few rolls a rest at most** (2 or 3): a saver gets a better counter, never a picked one.
  - **Per player**, as the stock is: a roll changes only its roller's counter.
  - **The relics only.** The upgrade cards are measured against the pod's hands; rerolled, they would let a player pick
    what the pod deals by chance, and the pod would be a lesser gift.
  - **Shown as a beat of GOOBER's**: the robot sweeps the counter and lays out new goods, each item set down as at the
    build-up.
  - **A paid random item**: Gold can be bought with Robux, so the dice is behind PolicyService as the mythic chest is
    (section 4), and hidden where it is restricted.
  - Prices from `relics.luau` and `run.luau`, set against what a rest's Gold buys at waves 20, 40 and 60.
  - SAMM's shop has no dice (its clip, frame by frame), and whether its stock is shared in a squad is not known: the clip
    is solo and the fan wikis do not say.
- **The sell corner:** a shredder (a hopper the robot grinds things in), with a ring on the floor.
  Standing in the ring opens a small panel of your relics. Picking one sells a copy for half what it costs, and the
  robot drops it in and throws the Gold back (the coins fly as they always do, `CoinsController`).
- **The mythic chest, for Robux:** the shop's one Robux item. Held prompt at the chest, Roblox's purchase dialog, then
  the chest flies to the buyer and opens with its own effects. It gives **three things, all for this run
  only** (the user: no cosmetics for now, nothing in the game is good enough to be given by a chest except the bundles):
  relics and one-use abilities, none a dud. Duplicates stack, and at least one is Epic or better. Its odds are on the
  stall. Where PolicyService restricts paid random items, the chest is not shown (memory: paid random items policy).
  Price to be set beside the pad's 79 R$.
- **The rest's length:** 45 s today (`RestCore.SECONDS`), too short to shop; SAMM gives 90. While the robot is down,
  the rest lasts longer (about 75 s, to be measured), still ends 5 s after everybody has extracted or sent their pod
  back (`CHOSEN_SECONDS`), and the robot takes off with the empty pods. No GO TO SHOP teleport: places are walked to
  (memory), with the pod's guide pointing at the stall the way it points at the pod.
- **Never:** a stall over a fight. It comes only at the rest, which no event, pod or boss shares, and a mission holds
  back its rests, so the robot comes with them.

**Decided** (the user's, 2026-12-18): the chest gives three goods; two of each good a player a rest, as SAMM's `x2`;
the one-use slot is cast at once by its key (2) or a tap, and on a pad by RB so R2 keeps firing (the hotbar never
selects it; 2026-12-19: a slot an ability on the hotbar, copies of one stacking in its slot, keys 2 to 0, ten slots with the gun's,
RB the first); the robot comes at every rest, which lasts 90 s with it (SAMM's), still ending 5 s after everybody has
chosen; the dice 3 rolls a rest, each twice the last; round 4's layout. SAMM's prices climb with the wave ($585 an item
at wave 24, $1,506 at wave 40, a rarer one three times that): ours are waves of one player's Gold at the rest's wave,
a relic at a chest's price for its rarity (Common 0.75 waves, Rare 1.65, Epic 3, Legendary 5.25; twice that until 2026-12-25), a card 1 to 6, an
ability 1.5, the dice 1, 2, 4; first numbers, balanced with everything else later.

**Built 2026-12-18** (Architecture.md, "The trader robot's stall"; played in a Game place playtest by probe on Fossil
Dig, not yet by a person): the stall where the map places it (or on open floor by the squad), its goods set down one by
one with their prices lettered, buying, the dice, the sell corner (the squad screen's DROP reads SELL in the ring), the
one-use slot and its key, the Mythic Chest as product 3747575815 at 99 Robux (its picture the model's render), flying to
its buyer and opening on its three goods, and the HUD's Gold packs beckoning at a buy refused for Gold (section 6's
wobble). **The robot's and the chest's clips are uploaded and wired, 2026-12-18** (the user: "the robot clips and the
chest clips are good"; Architecture.md, "The trader robot's stall"; played in a Game place playtest by probe on Fossil
Dig, not by a person): GOOBER comes down, conducts its stands up and draws every good out of its jacket onto its pad,
snaps a good down again after a buy, sweeps and deals a new counter for the dice, shrugs at a refusal, flinches as the
shredder bites, throws its arms up at the Mythic Chest and waves as it leaves; the chest bursts up out of its hole,
peeks, flies to its buyer, pops open and spits its three goods one at a time (the server hands each over as it is
spat), then flies home and dives. Each price stands over its good in the world's lettering as in Survive a Million
Monkeys' shop (the plate under it standing up as it comes on), and a good's prompt shows the HUD's tip over it (name,
rarity, what it does, stock, copies held); the chest's tip carries its odds; a gold trail on the floor leads each player to the stall until they get there; GOOBER's signs fly beside its head
as cubes; Fossil Dig's hole is a cell wider (16 studs, the chest's wings 15.4 across). After the user's play, the same day: GOOBER's face uploaded and booted as it lands; the
rest's cards only by the player's own pod; pods kept well off the stall; the chest pressed from round its crater; the
stall shown only once its models, clips and face are in. **Still to do**: every sound
(the stall still borrows the hunt's, the pod's and the Crusher's cues); and the Gold chests and the upgrade reroll in a match, not gated yet.
**The dice and PolicyService** (the user's, 2026-12-18): the dice go for a player who bought Gold with Robux this run,
where paid random items are restricted for them; everybody else keeps them. **The goods in vases** (the user's,
2026-12-18: "the abilities should not be cards, they should be goods in vases"): every upgrade and ability stands in
the stall's vase, its glass tinted by rarity or class.

## 7. Order of work

1. The segment in the profile and its refresh (a migration once live: DatabaseService).
2. The down revive toast and the keep-the-run offer (products exist).
3. The boss-wave boost and the NEW BEST pack (new products).
4. The whales' exclusives (new looks: PlanCosmetics.md).
5. Analytics and the A/B switch.
6. Section 6's additions, in the order the user picks: the wobble is the smallest.
7. The trader robot (section 8): the robot's concepts, then its model (rigid parts) and its face sheet, the stall's build-up filmed, the sell corner,
   then the mythic chest's model and opening; each shown before it is wired.

Sources: [FTC, Epic Games settlement](https://www.ftc.gov/node/80648),
[GamesRadar on the $245M order](https://www.gamesradar.com/fortnite-developer-ordered-to-pay-dollar245-million-to-players-tricked-into-making-unwanted-purchases),
[Lewis Silkin on the Digital Fairness Act and games](https://www.lewissilkin.com/insights/2026/11/12/come-on-now-play-fair-what-the-digital-fairness-act-means-for-video-games-102o9e6),
[Pinsent Masons on the DFA](https://www.pinsentmasons.com/out-law/analysis/digital-fairness-act-proposal-puts-video-game-monetisation-models-in-focus),
[University of Sydney on Roblox purchases](https://www.sydney.edu.au/news-opinion/news/2026/05/17/inside-the-pay-to-play-world-of-roblox-targeting-children-.html),
[Google Play and Kongregate on offer timing](https://android-developers.googleblog.com/2016/08/5-tips-to-help-you-improve-game-as-a-service-monetization.html),
[GameAnalytics on personalized offers](https://www.gameanalytics.com/blog/personalizing-offers-for-in-app-monetization-crazy-panda),
[Roblox monetization docs](https://create.roblox.com/docs/en-us/production/monetization).
