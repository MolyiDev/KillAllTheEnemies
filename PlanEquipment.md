# Equipment, and where everything comes from (plan)

What equipment does past a plain stat (damage kinds, passives, debuffs, tricks), which piece each boss and each bundle
gives, where every weapon and class comes from so a player who never pays still has a full ladder, and what Gems a run
pays. Planned 2026-12-03 from the user's brief, Survive a Million Monkeys' equipment, bundles and prices (the user's
screenshots), Ballarc's passives and debuffs (`../Ballarc/src/Global/Data`) and BeACastleLord's runes
(`../BeACastleLord/PlanRunes.md`). **The ground is built** (section 11); what is ahead is content: the kind pieces,
more tricks, the Siren, the free twins (section 12). Balance.md is the method for numbers, PlanWeapons.md the weapons,
PlanAbilities.md the classes.

## 1. The user's rules

- **Equipment comes from a boss or a shop bundle**, nothing else, three aside: the Commander Headset, everybody's first
  piece, squad Bravo's armor, which completed missions give (the user's, 2026-12-21), and the War Horn, the daily
  rewards' day 14 (the user's, 2026-12-30; PlanWeapons.md section 3).
  Never bought with Gems.
- **Weapons and classes come from one of three places**: Gems, a boss's drop, or a shop bundle.
- **A bundle is a monster with a class made for it** (section 6): the class, its weapon(s), one accessory, its
  movement and Gems; no title (2026-12-04). **Its equipment is one accessory, never a set**: every set is earned in
  play, and the accessory goes on over any of them.
- **Each bundle's accessory has a role of its own** (crowd control, damage, sustain, defence): no two do the same job.
- **Equipment sets are the bosses' alone** (the Berserk and Mage packs' sets were removed, 2026-12-04).
- **Four slots: head, torso, legs and an accessory.** The accessory is worn on the neck, the back or the waist, never
  the head (it goes with every helmet), and counts for no set (section 4.1).
- **A boss drops its own body**: the T-Rex its legs, the Spider Queen her fangs and her legs strapped onto the back.
- **Equipment favours weapons** through passives (damage kinds, area and the like, as Survive a Million Monkeys'
  Missile Launcher gives +8% explosion radius): reading them is a change to every weapon (section 2).
- **Greater rarities do crazier things**: a trick on screen, not "+x of a stat".
- **A player's first win over each boss drops one of its own pieces for sure**, picked at random. Only the first.
- **A player who never pays still has a ladder**: every weapon a bundle keeps leaves a hole at its tier and rarity,
  filled by a weapon a free player can get (section 7).
- **Gems stay scarce, so the player grinds**; the level road pays more on the way (section 9).

## 2. Damage kinds, passives and debuffs

Ballarc's passives (one registry every source adds into, each saying how it stacks) with BeACastleLord's way of making
them do something (a debuff's damage is a share of the blow that set it, a piece's hit a share of what woke it).

### 2.1 Every weapon has a kind

Bullet, Blast, Fire, Poison, Lightning, Sound, Melee, Beam, Arcane, Ice: each gun's in its data (`TGun.Kinds`). A
weapon of two kinds names each part's own (the Fireball's splash is Blast, the Electric Guitar's pyro Fire, the Hand
Crossbow's stack blowing Blast). A new weapon gets its kind when it is added.

### 2.2 Passives

One list (`PassivesCore`) and one sum a player in a match that equipment, sets, cards, potions and classes all add into:
Body (Max Health, Armor, Regeneration, Lifesteal, Walk Speed), Shooting (Damage, Fire Rate, Crit Chance, Crit Damage,
Boss Damage), one damage passive a kind, Shape (Area, Pierce, Pellets, Shove, Shot Speed, Duration, Charge),
Abilities (Haste, Ultimate Charge, Discount), Rewards (Kill Gold, Gems, Jackpot Chance, Boss Drop Luck).

- **A shape passive does what its weapon does, or nothing** (`PassivesCore.Shape` says which weapon reads which), and
  the equipment screen says so (section 2.6).
- **Pierce is the strongest shape passive** (a point is nearly a body a shot, Balance.md section 4): +1 at most, only
  on a Legendary or Mythic piece.
- Crit passives do nothing for the Eye Book, whose bursts are never crits.

### 2.3 Debuffs

Built in `DebuffsCore` / `DebuffsService`: Burn, Poison, Slow, Chill (to Brittle and its shatter), Shock (and its
strike), Curse, Execute. The rules they keep:

- **A debuff grows with the run because it is a share** (of the blow that lit it, of the body's health), never a flat
  number: Ballarc's flat 2 a second is nothing at wave 30.
- **Burn counts a hit's size, Poison counts hits**: Burn for slow heavy guns, Poison for fast ones.
- Left out: Freeze and Stun (no weapon or piece holds a body still, PlanWeapons.md section 2), Charm (the Zombie
  class's Outbreak), Magnetized and Repulsed (the pull and shove weapons already make).
- Every debuff is a tint on the body's own Highlight (no new one); its ticks are one `DamageMultiple` a beat.

### 2.4 How a piece uses them

A piece's lines are BeACastleLord's three kinds of rune: **a passive** (a number in the sum), **a mark** (a debuff its
wearer's hits of one kind now leave), **a striker** (a new hit when something happens). **A striker's hit is a share of
the hit that woke it, carries its piece's marks, and never wakes another striker**: two pieces never loop, and stacking
strikers widens a hit instead of multiplying it. Later, for a Mythic set: kinds answering each other (a shock on a
burning body blows up).

### 2.5 What changes for each weapon

Built: every number a passive changes is read through the shaped gun as it is dealt, on the server, in the range and
on every client, so what is drawn is what hits. Still to do: `tools/lune/guns.luau` taking passives in its overrides
file, so a weapon can be scored with a piece on.

### 2.6 The equipment screen

A piece's passives are stat rows, its tricks and marks a sentence with the numbers in the accent, and **a row lights
up when it helps a weapon in the player's loadout** ("+8% BLAST AREA: Rocket Launcher"), saying so when it helps none.
Not built yet.

## 3. What each rarity gives

Equipment has no tiers: its rarity is among every piece.

| Rarity | What it gives |
| --- | --- |
| Common | one body passive |
| Uncommon | one passive, more of it |
| Rare | a kind's damage and one of its shape passives, or a reward passive no card gives |
| Epic | a **trick** (a striker or a mark, with what sets it off and its recharge), and a passive |
| Legendary | a trick with a big show, and passives |
| Mythic | a trick that changes how its wearer plays, and the piece that closes its set |

### The rules for a trick

- **Something happens on screen every time it goes off**, with its own sound round (silent until then).
- **What sets it off varies in a fight or is the player's to choose** (kills, kills in a burst, a crit, a blow taken,
  low health, a cast, a landing, standing still, teammates near). Never "when you shoot": that is a flat bonus with a
  picture on it.
- **No two pieces do the same thing, and none copies a weapon, an ability or a class move.**
- **It never holds a body still**: it may shove, throw, slow for a moment or hurt.
- **Its damage grows with the run**: so many seconds of the held gun's damage (never a share of one shot:
  Balance.md section 11) or a share of the hit that woke it, never a flat number.
- **It acts on its own, never on the player's aim**: shots are never steered.
- **One `DamageMultiple` a pulse**, bodies from the spatial hash, no new Highlight.

## 4. Sets

Three pieces of one name, one a slot (`TEquipment.Set`): one boss's look and one rarity, a bigger boss a higher one.
**No set bonus** (the user's, 2026-12-22; it tied the pieces' tricks together before): pieces are picked one by one for how
somebody plays, so a new piece, a mission's too, is another choice for its slot and never breaks a set.

### 4.1 The accessory

A fourth slot outside every set (built 2026-12-04: `EquipmentCore.SET_SLOTS` is head, torso, legs).

- **Worn on the neck, the back or the waist, never the head** (R6's `NeckAttachment`, `BodyBackAttachment`,
  `WaistCenterAttachment`).
- **Free pieces fill it too**, so Robux never buys a slot play cannot fill (the Bravo Pack is one). A bundle's accessory
  sits in a boss's band: a trick for flavour, never bigger numbers.

## 5. The roster

Chances are each player's own roll as the boss dies (`EquipmentDropsService`); numbers are first guesses to measure.

### Everybody's

The **Commander Headset** (Head, Common, +20 max HP), worn over the avatar's own hair and hats
(`TEquipment.OverAccessories`). It took the Knight Helmet's place on 2026-12-21.

### Any completed mission: squad Bravo's armor

Built 2026-12-21, in place of the Knight Shoulders and the Hip Pack (not the game's style; their data stays, disabled, and
a save's own became the new ones: `DatabaseService`'s migration 2 -> 3). Bravo Helmet (Head, +30 max HP), Bravo Vest (Torso,
-10% damage taken), Bravo Boots (Legs, +5% walk speed), Bravo Pack (Accessory, +20% kill Gold), all Rare, no set bonus: by
the time all four are in, the boss sets are better and these are for their looks.

**One roll a mission** (`EquipmentDropsService.RollMission`, as a pod takes the player home, with the mission's prize):
`TEquipment.MissionChance`, 5% a piece, any mission, any difficulty, no luck passive. A piece owned already leaves its 5%
to nobody, so it is 20% for the first and 5% for the last: about 42 missions for all four on average.

### Every boss: the kind pieces

Not built. Every boss drops each at 3%, so any run can roll a piece for the weapon its player likes; Survive a Million
Monkeys' Missile Launcher stats on each (no trick):

| Slot | Piece | Passives |
| --- | --- | --- |
| Torso | **Bandolier** | +8% bullet damage, +5% crit chance |
| Head | **Blast Goggles** | +10% blast damage, +8% area |
| Head | **Fire Helmet** | +12% fire damage, burns last 1 s longer |
| Head | **Gas Mask** | +12% poison damage, puddles last 1 s longer |
| Legs | **Rubber Boots** | +12% lightning damage, shock builds 20% faster |
| Legs | **Bass Belt** | +12% sound damage, +8% area |
| Legs | **Knee Pads** | +12% melee damage, +10% shove |
| Head | **Laser Visor** | +12% beam damage, +10% kept past each body |
| Torso | **Rune Scarf** | +12% arcane damage, big moves a shot sooner |
| Legs | **Snow Boots** | +12% ice damage, chill builds 20% faster |
| Head | **Lucky Clover** | +10% boss drop luck |

### The Queen comes first (in the game 2026-12-23, not playtested)

The Spider Queen is the first boss and the T-Rex the second (PlanMissions.md section 2, "The roots"), so their sets traded places:
a bigger boss gives a better colour. Looks, names, models and tricks stayed. The user had it done before the missions' move.

| | Before | Now |
| --- | --- | --- |
| Queen's pieces | Rare, 4% each, a new one within 25 kills | Uncommon, 5%, within 15 |
| T-Rex's pieces | Uncommon, 5% each, within 15 | Rare, 4%, within 25 |

The power followed the colour: the numbers and how they were found are Balance.md section 11.

### The T-Rex (waves 15 and 45): the Tyrant set, melee and shove

Built (data in `Data/Equipment`, tricks in `TricksCore`): Rex Skull (Head, Epic, **Roar**), Fossil Plate (Torso, Legendary, **Bone
Shield**), Rex Legs (Legs, Mythic, **Stomp**, the user's). The set: every stomp grows the Fossil Plate back, and Roar
recharges twice as fast. A boss's first fall drops one of its own pieces the player lacks, by the pieces' chances,
never a kind piece.

### The Spider Queen (wave 30): the Brood set, poison and slows

Built: Silk Boots (Legs, Epic, **Silk Trail**), Queen's Fangs (Head, Legendary, **Bite**, every hit poisons), Spider
Legs (Torso, Mythic, six legs that stab and **Impale**). The set: the legs impale every 12 kills, their stabs carry the
Fangs' poison, silk under every body they impale. Not built: the **Silk Pouch** (Legs, Rare, +15% Gems a run pays; no
model).

The user's (2026-12-04): **the bite is her execution turned round** (the legs grab a body already killed and wind it in silk, the
fangs eat the bundle whole; its head alone until 2026-12-27, VFX.md 142); **the legs do the attacking**, as far as they reach ("not an effect"); **the legs bring the body to the
fangs**, never eaten at a distance; **running lays webs that show the slow's whole reach**. The Fangs are her jawbone
under the wearer's mouth, never her face as a mask or her head as a hood (Models.md 37).

### The bosses' other versions: one accessory each, never a set (the user's, 2026-12-24; both in the game, played by probe in both places, not yet by the user)

The Crystal T-Rex and the red Queen each give one accessory, **sure on the first kill**: the prize for ending their story. The Broken T-Rex
gives nothing of his own; all versions keep dropping their boss's set. The only free accessory was the Bravo Pack, which does no trick.

| Boss | Piece | Trick |
| --- | --- | --- |
| Crystal T-Rex | **Crystal Heart** (Accessory, Rare as his set), on the chest, his crystals out over the shoulder blades | Every 2 kills leave a crystal in the ground, 10 at most; the 10th pulls them all home to the wearer through the crowd |
| Red Queen | **Egg Sac** (Accessory, Uncommon as hers), four eggs in a torn silk bag on the right hip | Kills fill it, then it hatches 4 spiderlings that run at the monsters and bite for 10 s |

- **The pull is the Heart's only damage**: a crystal standing hurts nobody. A monster takes one blow a pull however many cross it (a boss too), so many
  seconds of the held gun (start at 1.5, the Stomp's), and is never dragged. No new crystal until the pull ends and a few seconds after: a nuke's kills would
  set it off over and over. One left 40 studs behind sinks and comes up at the next kill, so walking loses nothing. 40 with a full squad.
- **The sac fills again only once its four are gone**, so never more than 4 a player (16 a squad). At the end each jumps on the nearest monster and bursts. They are not
  enemies: each client draws them, the server deals the bites, no pathfinding, no place in the 600. A lighter mesh than the Spiderling's 816 triangles.
- On low graphics fewer of the others' are drawn, always all of one's own. Every number here is a first one: `run.luau` counts no accessory yet.
- **Where they are**: `TricksCore.TRICKS.CrystalPull` and `Hatch` hold every number (the sac: 30 kills, a bite 0.08 s of the gun every 0.55 s, a burst 0.4 s of it over 6 studs).
  `tools/lune/versiontricks.luau` prints what each is worth a kill beside the jar, the impale and GOOBER's bomb. Console: `trick crystals`, `trick hatch`.
- **The first boss piece is taught** (the user, 2026-12-27; Architecture.md, EquipmentService): a player could not tell a piece's power from its look.
- **Whoever beat the Crystal T-Rex before the Heart existed gets it as they load** (EquipmentService). Models.md and VFX.md have their sections.

### The armour packs' sets: removed

The Berserk and Mage sets (bought Minecraft packs) were removed on 2026-12-04 (ids 4 to 9 retired), so each boss drops
its own set alone.

### The bundles' accessories

One a bundle, Mythic, each with its own role and leaning to its bundle's weapon, its trick's readiness shown on the
piece:

| Bundle | Role | Piece | State |
| --- | --- | --- | --- |
| Minotaur | defence | **Trophy Belt** (skulls hung by melee kills; a blow taken breaks one, which takes half and bursts) | built |
| Lich | damage | **Phylactery** (a soul lantern floating beside the head, filled by kills near it, then soul rays) | built |
| Siren | sustain | first proposal a **Shell Necklace**: kills in quick succession build a song, at full song the wearer and teammates near heal and the Boombox and Guitar charge faster | later (the user's) |
| Starter Pack | service | **Mini GOOBER** (Epic, not a monster's: a small GOOBER by the shoulder; every 40 kills he throws his wearer a med kit if hurt, a bomb if crowded, else a bag of Gold; +10% Gold from kills) | built 2026-12-21, silent until its round |
| Dragon | damage | **Dragon's Hoard** (a small chest flying beside the left shoulder on a dragon's wings: every monster that pays its wearer Gold throws a coin in, six for a jackpot; at 25 it bursts and 24 burning coins fall on the monsters within 20 studs; +10% fire damage) | built 2026-12-31: not seen in Studio, its picture still to make |
| Gargoyle, Mandrake | open | none yet (`ShopCore` says so) | open |
| the next | open | none yet: the War Horn, and crowd control with it, went to the daily rewards' day 14 (2026-12-30, PlanWeapons.md section 3) | open |

Left out: the Crystal Orb and a floating wisp (a wisp does not go with a lich; it waits for a bundle it suits, a forest
spirit's, attacking with little rays; a healing wisp would copy the Vampire's Life Drain), the Headphones (a rock
star's, not a siren's). The Rocker Jacket's Stage Dive and the Platform Boots' Moonwalk wait for a boss of their own.

## 6. Bundles

Survive a Million Monkeys' (the user's screenshots): a class, one or two weapons, one piece of gear, a title and some
currency, 599 to 949 Robux (its 50,000 Gems there is about two and a half runs to wave 30).

### Ours

| Bundle | Robux | Class | Weapon | Accessory | Also |
| --- | --- | --- | --- | --- | --- |
| **Minotaur** | 849 | Minotaur | Double Axe (tier 4 Mythic) | Trophy Belt | 2,000 Gems |
| **Lich** | 899 | Lich | Skull Staff (tier 4 Mythic) | Phylactery | Glide, Lich Aura, 2,000 Gems |
| **Gargoyle** | 799 | Gargoyle | Boulder (tier 3 Mythic) | open | Stone Wings, Gargoyle Flight, 2,000 Gems |
| **Mandrake** | 649 | Mandrake | Frog Launcher (tier 2 Mythic) | open | Toad Ride, 2,000 Gems |
| **Witch** | 399 | Witch | Potion Flask (tier 1 Mythic) | none | Broom Ride, 2,000 Gems |
| **Dragon** | 999 (pass made, off sale) | Dragon | Dragon Claw (tier 4 Mythic) | Dragon's Hoard | Dragon Flight and Dragon Ride (the user's, 2026-12-31: wings alone are "not enough", the Gargoyle has them), Firestarter title, 2,000 Gems |
| **Slime** | 199 (pass made, off sale) | Slime | Slime Blaster (tier 1 Mythic) | none | Splatmaster title, 2,000 Gems (proposed: what every bundle gives); no movement (the user's: "for being a cheap one") |
| **Siren** | 949 (planned) | Siren | Boombox (tier 2 Legendary), Electric Guitar (tier 3 Mythic) | later | Gems |

- **A bundle is put on sale by one command**, `python3 tools/shop/create_bundles.py --create` (a dry run without it):
  its pass and gift product made from its offer in `ShopCore` (name, price, words) and its pictures
  (`Assets/ui/store/make.py`), both ids written into `EGamePasses` and `EProducts`, which is all the shop waits for.
- **The Dragon's and the Slime's passes and gifts are on Roblox, OFF SALE** (2026-12-31, the user's yes): while a pass is off sale the shop leaves its card out (`ShopController`'s `OffSale`), so players see neither. **As that publish goes live, and not before: `ask-terminal 'python3 tools/shop/create_bundles.py --sale DragonBundle SlimeBundle'`**
  (with `--retext DragonBundle`: its accessory came after the pass was made). On sale sooner, somebody could buy on Roblox's page what the live game has not got; published without it, neither card shows.
- **A bundle whose pass is not made (its ids 0) is nowhere for players**: on no
  card, badge or theatre show, and what only it gives (its weapon, its movements) in no list of who lacks it
  (`ShopCore.IsHeldBack`), nor its weapon by another door (`IsGunHeldBack`: GOOBER's loaners, the weapon pads, the range's
  TRY; the black market sells no bundle's weapon). Studio and the test copies show it all (`ShopCore.SHOWS_UNMADE`; a purchase there does nothing), and
  the console's STORE gives it whole, kept as a bought one is. `lune run tools/lune/unmade.luau "$PWD"` checks it. Their pages show
  the class's picture: neither has a live show (UI.md, "the shop's bundle shows") nor a badge picture yet. Their titles
  are the ones maxing the class gives (`TGoal.OrBundle`), where the others' bundles have a title of their own.
- **A bundle's price climbs with its class's rarity and its gun's tier** (the user's, 2026-12-16): Witch 499, Mandrake
  649, Gargoyle 799, Minotaur 849, Lich 899. **A gun or a class its buyer already owns pays its Gems price back**, as a
  pass and as a gift (`prizes.Grant`; the receipt's GEMS FOR WHAT YOU OWN).
- **Each holds its class's movement** (the user's, 2026-12-09: the look seen the most sells it): PlanCosmetics.md
  section 8.
- **Priced inside Survive a Million Monkeys' band** (599 to 949); about 2,000 Gems each.
- **The bundle is a monster and its class is made for it** (the user's, 2026-12-04: Berserker, Mage and Musician were
  the old names; Orc and Witch were less cool then, Skeleton read as a low-rarity class). The Siren's kit is still the
  user's to design. The Werewolf, Ghost and Vampire go to Gems or a boss (section 8).
- **No titles. An accessory, never a set**, and its weapons have free twins (section 7): Robux buys a theme and a look,
  never more than play can get. A bundle's weapon sits by its class's rarity (PlanWeapons.md).
- Also sold: the **Arsenal Bundle** (599: Twin Pistols, Auto Shotgun, Grenade Launcher, Harpoon Gun; all on Gems too,
  a shortcut, not a lock), the **Shark Launcher** pass (799 with 5,000 Gems, 2026-12-08), the **Starter Pack** (99).
  The Survivor bundle is gone. **The Tornado Fist's pack** (a tier 4 Mythic sold for Robux only, the Eye Book its free
  twin) is planned, its price open.

## 7. Weapons: where each comes from, and the ladder

**The rule**: every tier keeps a weapon at every rarity a free player can get. A weapon a bundle keeps has a **free
twin** of its tier and rarity, scored in the same band (Balance.md section 3), never under it, and plainer than the paid
one. A bundle weapon that is an extra at a rarity another already leaves (the Double Axe beside the Skull Staff) needs
no second twin.

| Tier | Common (free) | Uncommon (Gems) | Rare | Epic | Legendary | Mythic |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Pistol | UZI, Revolver | Twin Pistols | Fireball, Flare Gun (Plus members') | Hand Crossbow | Spatula (the free one), **Potion Flask (Witch)** |
| 2 | Double Barrel | SMG, Pump Shotgun | Auto Shotgun | Whip | **Boombox (Siren)** / free twin | Dice Cup (the free twin), **Frog Launcher (Mandrake)** |
| 3 | Assault Rifle | AK-47, Sniper | Grenade Launcher, SCAR (the free rewards') | Freeze Ray | Lightning Staff | **Electric Guitar (Siren)**, **Boulder (Gargoyle)**: both bundle-only, so the free twin must be built (the Prism Gun) |
| 4 | Minigun | Heavy Sniper, Machine Gun | Rocket Launcher | Harpoon Gun (also the Arsenal's); Ice Hammer (planned, open) | Laser Cannon | Eye Book (the free one), **Double Axe (Minotaur)**, **Skull Staff (Lich)**, **Tornado Fist (its own pack)**, **Shark Launcher (its own pass)** |

The rest stay on Gems, some also a shortcut in a bundle or a day's reward (the AK-47 in the Starter Pack, the
Rocket Launcher on week 1's day 7). In code: `TGun.Bundle` (never sold for Gems by `LoadoutService`, warned if named
as a day's prize); a bundle's gun keeps its `Price` as its worth; the weapons screen shows the bundle in its place.

**The free twins** (the user picks them later; recommended from PlanWeapons.md section 5):

| Hole | Taken by | Recommended | Other picks |
| --- | --- | --- | --- |
| Tier 2 Legendary | Boombox | **Moon Dagger**: thrown like a boomerang, cuts the line out and back (`lunar_crescent_dagger`) | Saw Launcher |
| Tier 3 Mythic | Electric Guitar, Boulder | **Prism Gun**: a beam that splits into a rainbow fan at the first body | Shrink Ray |
| Tier 4 Mythic | Double Axe, Skull Staff, Tornado Fist | **the Eye Book**, on Gems since the Lich bundle took the Skull Staff (2026-12-05) | |
| Tier 4 Epic | none: the Harpoon Gun is on Gems too | the Ice Hammer, beside it or not (section 12) | |

## 8. Classes: where each comes from

Every class is sold for Gems and given by its bundle (the user's, 2026-12-09): Witch 4,000, Mandrake 8,000, Gargoyle
14,000, Minotaur 20,000, Lich 27,000 (`Price` in `Data/Classes`); Human is everybody's. Planned: the Zombie for Gems
(the waves every player fights, the first class to work toward), the Werewolf, Ghost and Vampire for Gems or a boss's
drop (bitten), the Siren with its bundle. A bundle's class is a side step, never stronger than a Gems one.

## 9. Gems

Built 2026-12-03: a run pays three times what it did (`RoundCore` `ROUND_GEMS` 6, `BOSS_ROUND_GEMS` 60), and the level
road pays about as much again (PlanLevels.md). The target, together about 800 Gems a run to wave 30:

| | Runs | Hours |
| --- | --- | --- |
| Tier 1 Mythic (2,000) | 2.5 | 1.2 |
| Tier 2 Mythic (4,500) | 5.6 | 2.7 |
| Tier 3 Mythic (9,300; 14,000 until 2026-12-25) | 11 | 5 |
| Tier 4 Mythic (26,000) | 32 | 15 |

One and a half to four times Survive a Million Monkeys' runs, the top a few weeks of play, the first specials in the
first session. What else is priced in Gems moves with it (gun and ability levels, `LoadoutCore.LevelCost`, the Gem
packs, daily rewards, missions). Still to write: `tools/lune/gems.luau`, adding up a week of play (runs, missions,
daily rewards, the road) and printing when each ladder step is reached, before any number moves.

## 10. Balance

- `run.luau` wears a boss's whole set (`lune run tools/lune/run.luau "$PWD" 1 45 Tyrant|Brood`; `tools/lune/worn.luau`
  plays its tricks); one piece alone and the accessories are not modelled yet. Each boss fight is timed with a whole
  Mythic set on: it must not drop to about a minute (Balance.md section 9, step 4).
- The kind and shape passives move each weapon's score: run `guns.luau` with each set's passives on, so no set lifts a
  weapon past its tier's next starter by more than the whole set's share (**+30% at most**).
- A bundle weapon and its twin are placed in their tier's band with `guns.luau` like every special.

## 11. What is built, and what is left

Built (2026-12-03 to 12-04; each system's doc has the detail):

- **Passives** (`PassivesCore`, the match's `Utils/passives`, the client's `Utils/wornEquipment`), **kinds**
  (`TGun.Kinds`), **a weapon shaped by what its holder wears** (`PassivesCore.Shape`, on the server, the range and
  every client; the weapons screen's ? says each special's big move as the worn pieces make it).
- **Debuffs** (`DebuffsService`, `DebuffsCore`, tints through `EnemiesController.SetTint`); the Freeze Ray and the
  Flare Gun set theirs by themselves (`TGun.Marks`).
- **Drops**: fights counted by boss (`TProfile.BossFights`), a boss's first fall drops one of its own pieces for sure,
  and so does the 15th (the Queen's 25th) in a row with nothing new, Drop Luck multiplies every chance.
- **Shop**: bundles holding equipment; `TGun.Bundle`.
- **Tricks**: `TricksCore`, one kind module a trick on each side (`EquipmentTricksService/Tricks`,
  `EquipmentTricksController/Tricks`), played in a match and in the lobby's range (`tricksArena`, `RangeTricksService`).
  The Tyrant set (Models.md 36, Animations.md 29, VFX.md 62), the Brood set (Models.md 37, Animations.md 30, VFX.md
  63), the Phylactery and Trophy Belt (Models.md 39, Animations.md 32, VFX.md 65).
- **The accessory slot** (section 4.1), with the equipment page's fourth slot.
- **Console**: `passive <name> <value> [who]`, `debuff <name> [strength] [radius]`, `trick ...`, `gear give`.

Left:

1. Every other piece's trick, and sound rounds for the silent ones (the Trophy Belt, the Tyrant's `StompReady`).
2. Content: the kind pieces (a `Drop` for any boss), the Silk Pouch, the Siren and its bundle, the Gargoyle's and
   Mandrake's bundle accessories, the free twins.
3. The equipment screen's row that lights for a gun in the loadout (section 2.6).
4. `tools/lune/gems.luau` (section 9); `guns.luau` with passives in its overrides (section 2.5); `run.luau` with one
   piece and with accessories (section 10).
5. Not balanced: no tool counts a trick past the whole sets.

## 12. The user's calls still open

1. The Siren's class kit and its accessory (later).
2. The free twins (later).
3. Which free pieces join the Hip Pack in the accessory slot (the Lucky Clover, the Silk Pouch, the kind pieces).
4. The Tornado Fist's pack: its price and whether anything else comes with it.
5. Tier 4's Epic: the Harpoon Gun alone, or the Ice Hammer beside it.
6. The Gargoyle's and Mandrake's bundles: the accessory; the Mandrake's pass.

Found in a lobby playtest on 2026-12-04, not looked at since: the Hip Pack and the Rex Legs both hang off
`WaistCenterAttachment` (the pack's belt and the Rex pelvis in one place).
