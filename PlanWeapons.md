# Weapons (plan)

The special weapons above each tier's plain guns: what each one is, which model it uses, and what has to be built.
Planned on 2026-11-30; only the rarity by tier (section 1) is done. Balance.md is the method for the numbers; this file is what to make.

The models were picked by the user from renders of the downloaded packs (`~/Downloads/models`):
`Assets/models/GunSources/candidates/preview/` (`tier1.png` to `tier4.png` the roster, `more.png` section 5's ideas,
`books.png` every grimoire closed and open; `render.py` beside it draws them again). **The user's picks:**
the Multi Pistol, the Spatula, the Ice Hammer, the Lightning Staff and the grimoires. The other ideas stay in the plan
too (the user, 2026-11-30: "I like your other ideas too").

## 1. Rarity is by tier

A gun's rarity says how special it is **inside its tier**, not among every gun in the game (the user, 2026-11-30:
"they are uncommon in their tier"). Every tier reads the same:

| Rarity | In every tier |
| --- | --- |
| Common | the free starter |
| Uncommon | the plain paid guns |
| Rare, Epic, Legendary, Mythic | the special weapons below, each killing in its own way |

- **Done (2026-11-30):** the AK-47, SCAR, Sniper, Heavy Sniper and Machine Gun went from Rare to Uncommon, in their
  data, in `GunSources/BlockyPack/guns.py` and by folder (`GunsCore.GetModel` loads from
  `Assets/models/Guns/<Rarity>/`, so their models moved to `Uncommon/`; `Rare/` is empty until the specials). Balance.md
  section 2 says the new rule.
- **The shop's featured offer**: `ShopCore.FeaturedOffer` sells the gun on show through the offer of its rarity, and
  falls back to `FeaturedLegendary`. The featured guns today (Heavy Sniper, Machine Gun) are Uncommon and go out as the
  Legendary offer (449 R$). Once the specials are in, `ShopCore.FEATURED_GUNS` takes the Legendary and Mythic ones.

## 2. Limits to design inside

- **The ladder caps power in tiers 1 to 3.** Every step of a run must be a step up (Balance.md section 1), so even a
  Mythic pistol has to lose to the Double Barrel. Only tier 4 has no gun above it; its cap is that a boss fight never
  drops to about a minute (Balance.md section 9, step 4).
- **There is not room for four more steps in tiers 2 and 3.** Balance.md section 3 wants every pricier gun of a tier
  to score above the one before, by 5-15%. Between each tier's best paid gun and the next starter (scores of
  2026-11-29):

  | Tier | Best paid gun | Next starter | Room | Guns that fit at 5% steps |
  | --- | --- | --- | --- | --- |
  | 1 | Revolver 0.90 | Double Barrel 1.59 | x1.77 | 11 |
  | 2 | Pump Shotgun 2.44 | Assault Rifle 2.82 | x1.16 | 2 |
  | 3 | Sniper 4.31 | Starter Minigun 4.70 | x1.09 | 1 |

  **Open, the user's call.** The recommendation: rarity buys a new way to kill and a look, not more score. Every
  special scores at least its tier's best Uncommon and under the next starter, and the specials of one tier sit side
  by side in that band, each strongest where its mechanic shines (a crowd, a line, a boss). Balance.md section 3's
  "power follows price" then holds for the Common and Uncommon guns only. The other ways out: raise the next tier's
  starters (a whole-run rebalance, Balance.md section 9) or put fewer specials in tiers 2 and 3.
- **How long a tier is held.** A run holds tier 1 for waves 1 to 3 (under a minute of shooting), tier 2 for 4 to 9,
  tier 3 for 10 to 16 (the first boss), and tier 4 from 17 to the end (Balance.md section 9). A special of tier 1 is a
  minute's show, so its Gems stay low; the big showpieces earn their price in tiers 3 and 4.
- **Distinct mechanics.** No two weapons kill the same way. Section 5 marks the ideas that clash with one on the roster.
- **Melee always sends something out** (a slash, a ring, a pull). The crowd fills the screen and a boss's warnings
  punish standing close: a hammer that only hits what is in reach is a trap.
- **No weapon holds a body still: it may move one (a shove, a gather, a launch) or slow it for a moment** (the user,
  2026-11-30, building the Eye Book: "having a weapon that has crowd control is too strong"). Damage is balanced by the
  bodies' health growing with the waves; a hold works the same at every wave, and making bodies immune to it later
  would make the weapon pointless. The Double Barrel's `Knockback` is the measure: it moves bodies on every shot and
  they keep coming. A weapon's one rare big move may hold (the Eye Book's full hole), on a cooldown, and a body it held
  cannot be held again for a few seconds, so a party cannot chain it.
- **The trick shows on every shot.** Each special kills its own way on every shot, swing or kill; a plain gun with a
  move every few seconds feels less special than the guns below it. A Mythic may add a big move on top.
- **One button.** A phone has one fire button, held or locked for auto-fire, and no room for a second (the mobile
  controls rule). So no hold to charge and no right-click move: a player holds to keep shooting, not for a better
  shot. A weapon's big move comes on its own (every Nth shot, or a cooldown that throws it as the next shot).
- **Names are plain words a kid reads at a glance** (CLAUDE.md, Data): Spatula, Ice Hammer, Fire Book.

## 3. The roster

The user's picks say (picked). "Fits today" means the gun's data can already do it (`TGun`: `Pellets`, `SpreadDeg`,
`SplashRadius`, `Pierce`, `HitRadius`, `Knockback`); everything else is a piece from section 4.

### Tier 1 (pistols, waves 1-3)

| Rarity | Name | What it does | Model | Needs |
| --- | --- | --- | --- | --- |
| Rare | **Multi Pistol** (picked) | three flintlock barrels fanned out: one pull fires three balls in a fan, a pistol that shoots like a small shotgun | ours, built in the BlockyGunz kit (`GunSources/MultiPistol`, Models.md section 21); the voxelspawns `vs_pistol_multi` it replaced did not go with the pack | in the game (`Pellets` 3, a flat fan) |
| Epic | **Fire Book** (picked) | the brown grimoire opens and throws fireballs that burst on a body | `magicbook` / `magicbookopened` | splash fits today; the book's hold and open are new |
| Legendary | **Star Book** (picked) | the blue grimoire with the pink gem throws small stars that curve onto the nearest bodies | `magicbook4` / `magicbook4opened` | homing shots |
| Mythic | **Spatula** (picked) | swung in one hand, forehand and backhand in turn: each smack meets the nearest body in front (the gold wave it throws goes out to 12 studs), and a body it kills is batted off low and fast, a ragdoll trailing sparks, bowling over the bodies it flies through (each it kills batted on in turn). Every 8th swing is the flip: a giant gold ghost of the spatula scoops the nearest 6 in a wide sector and throws them high, each landing in a golden burst. The reference's own sparks pop round it at rest, and its three slots fill with light as the flip charges (the Eye Book's cube, on the model). A crescent of air sweeps out to the swing's exact reach with an arc on the floor where its damage stops. At the range the dummies are batted and bowled too | ours, a gold grill turner built in the BlockyGunz kit (`GunSources/Spatula`, Models.md section 26); the Tugkandeman `the_spatula` was its reference | **in the game, 2026-12-02** (Models.md 26, VFX.md 52, Balance.md section 3: 1.43, 34 a smack every 0.6 s, 2,000 Gems): `TGun.Spell` "Smack" (`WeaponService/Spells/Smack` on `SpatulaCore`), Hold "Melee" (`SpatulaController`, `spatulaMotion`), the corpses' flights through `launches`. Its templates wait for `spatula_effects.luau` to be pasted; silent until its sound round |

### Tier 2 (shotguns and SMGs, waves 4-9)

| Rarity | Name | What it does | Model | Needs |
| --- | --- | --- | --- | --- |
| Rare | **Auto Shotgun** | a shotgun that fires as fast as you click: the Pump Shotgun's eight pellets three times a second | ours, a magazine-fed shotgun on the AK's pattern built in the BlockyGunz kit (`GunSources/AutoShotgun`, Models.md section 25; `gold_vepr_12` was its reference for the parts) | **in the game, 2026-12-01** (Models.md 25, VFX.md 49): its own kit, `AutoShotgunFx`, in the shotgun's pink (the brake's blast fanning out of both sides, a red shell out of the port). Its templates wait for `gun_effects_5.luau` to be pasted; silent until its sound round |
| Epic | **Ice Hammer** (picked) | the slam sends out a ring of frost: bodies in it freeze over and shatter on the next hit. Frozen, a body still creeps on, or thaws after about a second (section 2: no hold) | `ice_hammer` (Tugkandeman) | the slam ring; freezing reuses foam's `Components.Brittle` |
| Legendary | **Flamethrower** | a short cone of fire that sets the crowd burning | **no model yet** | a stream, burning |
| Mythic | **Magnet Hammer** | the swing pulls the crowd in toward you, then the slam blows it apart. Toward you is what keeps it apart from the Eye Book, which gathers where you aim: a risk taken for the slam, not a shield. If that is not different enough, it goes back to section 5 | `magnet_hammer` (animated, glows) | the slam ring, a pull |

### Tier 3 (rifles, waves 10-16, the first boss)

| Rarity | Name | What it does | Model | Needs |
| --- | --- | --- | --- | --- |
| Rare | **Grenade Launcher** | grenades lobbed in an arc onto the aim: a body stops one and it blows, anything else bounces it once and it blows on the next touch or 0.4 s later | ours, a six-shot drum launcher built in the BlockyGunz kit (`GunSources/GrenadeLauncher`, Models.md section 24; `gold_m79` was its reference for the barrel, sight and stock) | **in the game, 2026-12-01** (Models.md 24, VFX.md 48): a lob (`TGun.Lob`, traced by `GunsCore.Lob` on every side), the rocket's flight and blast; the drum turns a sixth a shot (gunAction's `Cylinder`). Its templates wait for `gun_effects_4.luau` to be pasted; silent until its sound round |
| Epic | **Poison Book** (picked) | the green grimoire spits a glob that leaves a poison puddle: whatever walks through it melts | `magicbook2` / `magicbook2opened` | a ground zone |
| Legendary | **Lightning Staff** (picked) | every bolt jumps on to 4 more bodies near the one it hits | `awakened_mage_runestaff` (SamusDev) | chain hits. It renders thin and small: its head may need making bigger |
| Mythic | **Ghost Katana** | each swing throws a slash of pink petals that cuts through everything in a wide line | `sakura_ghostkatana` (glows) | mostly fits today (a big `Pierce` and `HitRadius`); the slash is the effect |

### Tier 4 (heavy, wave 17 to the end, two bosses)

| Rarity | Name | What it does | Model | Needs |
| --- | --- | --- | --- | --- |
| Rare | **Rocket Launcher** | rockets you watch fly, one a second, that burst in a 25 stud blast, throwing what they kill out of it and shoving the rest | ours, an RPG-7 built in the BlockyGunz kit (`GunSources/RocketLauncher`, Models.md section 23; `gold_rpg_7` was its reference for the parts) | **in the game, 2026-12-01** (Models.md 23, VFX.md 47): a shot that flies (`TGun.ProjectileSpeed`, dealt when it lands), splash, a shove out of the blast; the next rocket is pushed in from the front (gunAction's `Rocket`). Its sounds shipped 2026-12-01 (launch, flight, blast, the next rocket seated: Sounds.md section 8); its templates wait for `gun_effects_3.luau` to be pasted |
| Epic | **Summon Book** (picked) | the old tome with the blue gem opens and calls up a few spirit helpers that fly at the nearest bodies and fight beside you for some seconds | `magicbook3` / `magicbook3opened` | summons (`DefenseService`'s turret targeting, on bodies that move) |
| Legendary | **Doom Cannon** | hold to charge, let go for a beam that wipes a whole lane and scorches a boss. **Open:** hold to charge breaks section 2's one button (a phone holds to keep firing): the charge wants another trigger | `awakened_gunslinger_doomblaster` (SamusDev, glows) | a charge, a beam. Held with the hand inside its gold gauntlet, not like a rifle |
| Mythic | **Eye Book** (picked) | every shot is a small eye: where it lands it gathers the bodies within a few studs onto its point for about 0.3 s, then bursts (they keep coming, bunched up: its worth is the burst's, scored as splash). Every eighth shot, or on a cooldown, the eye opens all the way: the black hole, thrown as the next shot where you aim, drags the crowd in, then collapses and bursts; a body it pulled cannot be pulled again for a few seconds. The charge's growing cube is the cooldown shown on the book. No hold to charge (section 2) | `magicbook1` / `magicbook1opened` (the eye is on the back cover) | a pull, a burst |

## 4. What has to be built

Build a piece and the weapons on it come together. A weapon in brackets is one of section 5's ideas.

| Piece | Weapons | Reuses |
| --- | --- | --- |
| A melee swing (an arc in front, a swing clip, its hold) | Spatula, Ice Hammer, Magnet Hammer, Ghost Katana | **built with the Spatula (2026-12-02)**: a `TGun.Spell` swung in code (Hold "Melee": `spatulaMotion`, posed by its controller in both views), the sector and its nearest bodies in `SpatulaCore`. A hammer or a katana is a new spell and motion on the same hold |
| A slam ring | Ice Hammer, Magnet Hammer (Lava Hammer) | the enemies' Ring warning shape (`TelegraphCore`) as the footprint |
| A pull | Magnet Hammer, Eye Book | `EnemyMovementService.Push`, the other way. A gather, not a hold (section 2), weighed by the body (a Heavy shuffles, a boss does not move), and a body held by the Eye Book's full hole cannot be held again for a few seconds. Its worth is measured in `tools/lune/run.luau`: the share of bodies that reach the player, against the Machine Gun's |
| Ground zones (burning, poison) | Poison Book, Flamethrower's fire (Lava Hammer, Meteor Staff) | the Spider Queen's web patch for the drawing and the footprint |
| Chain hits | Lightning Staff (Tesla Gun) | the spatial hash |
| Homing shots | Star Book (Dragon Staff) | |
| A charge | Doom Cannon (Railgun) | holding the aim (`WeaponController`'s focus). Open: a phone has no aim button and its fire button is held to keep firing (section 2) |
| Summons | Summon Book (Dragon Staff) | `DefenseService`'s turret targeting |
| The book's hold | every grimoire | one hold and an open clip for the five covers: built once, all five books are in |
| A launch on the kill | Spatula | **built (2026-12-02)**: `Client/Utils/launches` hands EnemiesController the flight the server bowls along, and the ragdoll flies it under its own gravity |

## 5. More ideas

Not on the roster yet. Each says where it would fit and what it clashes with.

**With a model** (rendered in `more.png`):

| Name | Fits as | What it does | Model | Note |
| --- | --- | --- | --- | --- |
| Triple Pistol | tier 1 Rare | three barrels side by side, all firing straight | `vs_pistol_3` | the Multi Pistol's twin: one or the other |
| Spoon | tier 1 Mythic | a bonk that launches | `spoon_of_death` | the Spatula's twin, and a plainer model (seven blocks) |
| Moon Dagger | tier 1 or 2 Legendary | thrown like a boomerang, cuts through the line out and again on the way back | `lunar_crescent_dagger` | a return flight |
| Poison Rifle | tier 3 Epic | shots leave poison puddles | `vs_rifle_alchemy` (animated) | the same as the Poison Book: one or the other |
| Lava Hammer | tier 4 Epic | the slam cracks the floor into lava that burns whoever walks in | `molten_obsidian_hammer` (glows) | the slam ring plus a ground zone |

**With no model yet:**

| Name | Fits as | What it does | Note |
| --- | --- | --- | --- |
| Saw Launcher | tier 2 or 3 | saw blades that bounce between walls and bodies | ricochet is new |
| Freeze Ray | tier 3 | a beam that slows, then freezes solid | close to the Ice Hammer's freeze: give it the slow alone, or skip it |
| Tesla Gun | tier 3 or 4 | an arc that sticks to one body and leaps to the next | the Lightning Staff's chain: one or the other |
| Chicken Gun or Rubber Duck Launcher | tier 1 or 2 | a meme gun whose ammo explodes with a squawk | splash fits today; its sound is the point |
| Railgun | tier 4 | one shot through the whole map, a hum before it fires | the Doom Cannon's charge |
| Dragon Staff | tier 4 Mythic | calls a small dragon that flies ahead breathing fire for a few seconds | summons and burning |
| Meteor Staff | tier 4 | calls a meteor down where you aim | close to the Orbital Cannon ultimate: make it smaller and often, or skip it |
| Laser Minigun | tier 4 | a beam that grows thicker the longer it is held | a beam |

**The Gold Guns pack is better as skins** (`TGun.Skins`): a Gold AK-47 or a Gold Sniper on the guns already in, so no
two weapons kill the same way. Its M79, RPG-7 and Vepr-12 are used above as models only.

## 6. The models

- **Formats.** The Tugkandeman weapons and the Gold Guns are Blockbench files (`.bbmodel`), as the BlockyGunz pack
  was (Models.md section 20 is the way in). The grimoires, the flintlocks, the Lightning Staff and the Doom Cannon are
  Minecraft item models (`.json` plus their PNGs): open each in Blockbench and save it as a `.bbmodel` first.
- **Glow.** These packs keep what glows in a separate `<texture>_e.png` that a shader lays over the base in Minecraft.
  In game it is the emissive mask (every gun has one: `gunSpin`'s heat). The renders merge it in.
- **The Ghost Katana's UVs** are written for the model's 32 while its texture says 64: read at 64 its blade does not
  show. Its in-game JSON draws it at 32.
- **Animated textures** (the Magnet Hammer's sparks, the Ghost Katana's petals, the Poison Rifle's flask, the
  Spatula's sparks) are strips of frames; the renders show the first.
- **Licences.** The SamusDev packs (Lightning Staff, Doom Cannon) allow editing for "your servers or contents" and
  forbid reselling the models; written for Minecraft, so confirm a Roblox game is covered. The Tugkandeman,
  grimoire, voxelspawns and Gold Guns folders hold no licence file: confirm each before upload.
- **Renders.** `candidates/render.py` draws them offline through `bbrender.py`
  (`Assets/models/GunSources/StarterMinigun/`), glow and the Ghost Katana's UVs included. Each card is sized to its
  own model, so sizes do not compare across cards.

## 7. Order of work

1. The user's call on section 2's open question (the rarity by tier is done).
2. The book's hold and open clip, then the Fire Book: the first special in, on splash that fits today.
3. The Multi Pistol and the Rocket Launcher, which fit today: the specials' price bands and the weapons screen's
   look for Rare to Mythic, on guns that need no new piece.
4. One piece at a time from section 4, each with the weapons it opens: the melee swing (built with the Spatula,
   2026-12-02: the Ice Hammer next on it), then
   the slam ring, the pull, chain hits, ground zones, homing, the charge, summons.
5. For each weapon: its numbers with an overrides file in `tools/lune/guns.luau` (Balance.md section 5), its model
   (section 6), its effects and its sound round. A weapon stays silent until its sound round.
6. `ShopCore.FEATURED_GUNS` takes the Legendary and Mythic specials.
