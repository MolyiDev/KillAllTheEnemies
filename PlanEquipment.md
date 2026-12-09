# Equipment, and where everything comes from (plan)

What equipment does past a plain stat, the damage kinds, passives and debuffs that let a piece favour a weapon, which
piece each boss and each shop bundle gives, where every weapon and class comes from so a player who never pays still
has a full ladder, and what the Gems a run pays have to become. Planned on 2026-12-03 from the user's brief, Survive a
Million Monkeys' equipment, bundles and weapon prices (the user's screenshots), Ballarc's passives, augments and
debuffs (`../Ballarc/src/Global/Data`) and BeACastleLord's debuffs and runes (`../BeACastleLord/PlanRunes.md`,
`src/Global/Data/Runes`). Section 11 says what is built. Balance.md is the method for the numbers, PlanWeapons.md the weapons,
PlanAbilities.md the classes.

## 1. The user's rules

- **Equipment comes from a boss or from a shop bundle**, nothing else (the Knight Helmet, everybody's first piece,
  aside). It is never bought with Gems.
- **Weapons and classes come from one of three places**: bought with Gems, dropped by a boss, or in a shop bundle.
- **A bundle is a monster, and holds a class made for it** as Survive a Million Monkeys' do (section 6): **the class,
  its weapon(s), one accessory and Gems**, no title (2026-12-04). **Its equipment is one accessory, never a set**
  (2026-12-04): every set is earned in play, and the accessory goes on over any of them.
- **Each bundle's accessory has a role of its own**: crowd control, damage, sustain, defence... no two bundles'
  accessories do the same job (2026-12-04).
- **Equipment sets are the bosses' alone** (2026-12-04): the Berserk and Mage sets (the bought Minecraft packs) are
  removed, so each boss drops its own set.
- **Four slots: head, torso, legs and an accessory** (2026-12-04). The accessory is worn on the neck, the back or the
  waist, never the head (it goes with every helmet), and counts for no set (section 4.1).
- **A boss drops its own body**: the T-Rex its leg armour (it has strong legs), the Spider Queen her fangs and her
  legs, the legs strapped onto the player's back.
- **Equipment favours weapons**: damage kinds (fire, lightning, blast...), their area and the like, as Survive a Million
  Monkeys' Missile Launcher gives +8% explosion radius and +10% explosion damage. They are **passives**, and reading
  them is a change to every weapon (section 2).
- **Greater rarities do crazier things**: a trick on screen, not "+x of a stat".
- **The first time a player beats each boss, it drops one of its pieces for sure**, picked at random. Only the first.
- **A player who never pays still has a ladder**: every weapon a bundle keeps for itself leaves a hole at its tier and
  rarity, and that hole gets a weapon a free player can get (section 7).
- **Gems stay scarce, so the player grinds**, and a level road pays more on the way (section 9).

Survive a Million Monkeys has three slots (head, torso, legs), the three ours had before the accessory, and its boss
drops are shown chances, not promises (its Cove Bling is the Prototype's at 5%, its Tiki Skirt the Cove King's at 15%).

## 2. Damage kinds, passives and debuffs

The best of the two: **Ballarc's passives** (one registry of stats every source adds into, each with how it stacks)
and **BeACastleLord's way of making them do something** (a debuff's damage is a share of the blow that set it, a hit a
piece makes is a share of what woke it, and every way of hitting is one of three kinds: a stat, a mark, a striker).

### 2.1 Every weapon has a kind

A kind is what a weapon's damage is, so a piece can name it. Most weapons are one kind; a few are two, each part of
them its own.

| Kind | Weapons |
| --- | --- |
| **Bullet** | Pistol, UZI, Revolver, Multi Pistol, SMG, Double Barrel, Pump Shotgun, Auto Shotgun, Assault Rifle, AK-47, SCAR, Sniper, Minigun, Heavy Sniper, Machine Gun; the Hand Crossbow's bolt; the Harpoon Gun's harpoon (its slam Blast) |
| **Blast** | Rocket Launcher, Grenade Launcher, Dice Cup, the Hand Crossbow's stack blowing, the Fireball's burst |
| **Fire** | Fireball, the Electric Guitar's pyro, Flare Gun |
| **Poison** | Poison Flask |
| **Lightning** | Lightning Staff (its bolt, jumps and thunder strike) |
| **Sound** | Boombox, the Electric Guitar's strum |
| **Melee** | Spatula, Whip, Ice Hammer, the free twin Moon Dagger, the Double Axe |
| **Beam** | Laser Cannon, the free twin Prism Gun |
| **Arcane** | Eye Book, Skull Staff, Tornado Fist |
| **Ice** | Ice Hammer's frost |

### 2.2 Passives

One list of stats (`Data/Passives`, Ballarc's shape: each says how it stacks, added, multiplied or flat), and one
sum per player in a match that equipment, sets, cards, potions and classes all add into. `TEquipmentStat` becomes a
passive's name, and the cards and potions move onto the same list, so "+10% damage" means one thing everywhere.

| Group | Passives |
| --- | --- |
| Body | Max Health, Armor, Regeneration, Lifesteal, Walk Speed |
| Shooting | Damage, Fire Rate, Crit Chance, Crit Damage, Boss Damage |
| Kinds | one damage passive a kind: Bullet, Blast, Fire, Poison, Lightning, Sound, Melee, Beam, Arcane, Ice Damage |
| Shape | **Area** (every radius, reach and cone a weapon deals in), **Pierce** (a bullet goes through one more, a chain jumps once more, a beam keeps more past each body), **Pellets** (one more pellet or ball), **Shove**, **Shot Speed** (what flies), **Duration** (debuffs, puddles, slows), **Charge** (a weapon's big move comes a shot sooner) |
| Abilities | Haste, Ultimate Charge, Discount |
| Rewards | Kill Gold, Gems, Jackpot Chance, Boss Drop Luck |

**A shape passive does what its weapon does, or nothing**, and the equipment screen says which (section 2.6). Each
weapon reads these:

| Weapon | Area | Pierce | Pellets | Shove | Shot Speed | Duration | Charge |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Plain bullet guns | | yes | | | | | |
| Shotguns, Multi Pistol | | yes | yes | yes | | | |
| Snipers | the shot's width (`HitRadius`) | yes | | | | | |
| Fireball | the burst | | | yes | yes | | |
| Hand Crossbow | the blow | | | | yes | | |
| Spatula | the sector, the flip | | | the bat | | | the flip |
| Whip | the sweet spot | | | yes | | | |
| Boombox | the ring | | | the drop | | the slow | the drop |
| Dice Cup | every blow | | | yes | | | the lucky throw |
| Grenade, Rocket Launcher | the blast | | | yes | yes | | |
| Poison Flask | the splash, the puddle | | | | | the puddle | |
| Lightning Staff | the jumps, the strike | one more jump | | the strike | | | the strike |
| Flare Gun | | | | | yes | the burn | |
| Electric Guitar | the cone | | | yes | | | the pyro |
| Laser Cannon | | more kept past each body | | | | | |
| Harpoon Gun | the slam | one more carried | | the slam | the flight | | |
| Eye Book | the gather, the burst | | | | | | the hole |
| Double Axe | the sweep's reach, the slam's burst and fissure | | | yes | | | the slam |

Crit passives do nothing for the Eye Book, whose bursts are never crits (Balance.md section 3). **Pierce is the
strongest shape passive** (a point of it is nearly a body a shot, Balance.md section 4): +1 at most, and only on a
Legendary or Mythic piece.

### 2.3 Debuffs

What a hit can leave on a body. Ballarc and BeACastleLord hold the same ten (Bloodmark, Burn, Charm, Curse, Freeze,
Magnetized, Poison, Repulsed, Slow, Stun). Taken here:

| Debuff | What it does | Grows with the run because | Set by itself |
| --- | --- | --- | --- |
| **Burn** | a share of the blow that lit it every second, for 3 s; a new hit keeps the hotter fire and the longer time | it is a share of the blow, BeACastleLord's way (Ballarc's flat 2 a second is nothing at wave 30) | the Fireball, the pyro |
| **Poison** | a stack a hit up to a cap, each stack a share of the body's health a second (a boss takes a tenth) | it is a share of health | the Poison Flask's puddle |
| **Slow** | walks slower for a moment; never a boss | | the Boombox (`EnemyMovementService.Slow`) |
| **Chill** | each hit chills a little, slower each time; chilled through, the body is **Brittle** for a moment (takes more from every blow, shatters if it dies so) and thaws, and cannot be chilled again for 2 s | Brittle is a share | the Ice Hammer (foam's `Components.Brittle`) |
| **Shock** | each hit builds it; full, a strike branches from the body to the ones round it and the build empties | the strike is a share of the hits that built it | the Lightning Staff |
| **Curse** | takes 5% more from everybody a stack, up to 50% | a share | none: a party piece's |
| **Execute** | a body under a share of its health dies at once (never a boss) | a share | none |

**Left out**: Freeze and Stun stop a body (no weapon or piece holds a body still, PlanWeapons.md section 2; BeACastleLord
dropped its Freeze to a chill for the same reason). Charm is the Zombie's Outbreak (PlanAbilities.md). Magnetized and
Repulsed are the pull and the shove weapons already make.

BeACastleLord's lesson on which debuff suits which weapon: **Burn counts a hit's size, Poison counts hits**, so Burn is
for the slow heavy guns and Poison for the fast ones. Every debuff is a tint on the body's own Highlight (no new one) and
its ticks are one `DamageMultiple` a beat (`isTick`, as the flask's puddle ticks).

### 2.4 How a piece uses them

A piece's lines are BeACastleLord's three kinds of rune, made for equipment:

- **A passive**: a number added to the sum (+10% blast damage, +8% area).
- **A mark**: a debuff its wearer's hits of one kind now leave ("your bullets poison", "your blasts curse").
- **A striker**: a new hit when something happens (a body killed bursts, a crit arcs, a blow taken throws shards).

**The one rule for strikers**: a striker's hit is a share of the hit that woke it, it carries its piece's marks, and it
never wakes another striker. So two pieces never loop, and stacking strikers widens a hit over more bodies instead of
multiplying it on one.

**Later, for a Mythic set**: kinds answering each other (No Rest for the Wicked, through BeACastleLord): a shock on a
burning body blows up, fire on a poisoned one burns harder.

### 2.5 What changes for each weapon

- `TGun.Kinds` (one or two kinds a weapon, each part of a two-kind weapon naming its own).
- Every number a passive changes is read through it as it is dealt, on the server and in the range: `GunsCore` for
  bullets, each spell's Core for its own (`BoomboxCore`'s ring, `DiceCore`'s blows, `FlaskCore`'s puddle...). Every
  client draws a weapon's area and reach from the same sum, so what is drawn is what hits (a player's blow is dealt a
  little past what is drawn: `BoomboxCore.Tune.GRACE`).
- `tools/lune/guns.luau` takes passives in its overrides file, so a weapon can be scored with a piece on.

### 2.6 The equipment screen

A piece's passives are stat rows, its tricks and marks a sentence with the numbers in the accent (Survive a Million
Monkeys' way), and **a row lights up when it helps a weapon in the player's loadout** ("+8% BLAST AREA: Rocket
Launcher"), and says so when it helps none of them.

## 3. What each rarity gives

Equipment has no tiers, so its rarity is among every piece (a gun's is inside its tier).

| Rarity | What it gives | From Survive a Million Monkeys |
| --- | --- | --- |
| Common | one body passive | Standard Issue: +10 max HP |
| Uncommon | one passive, more of it | |
| Rare | a kind's damage and one of its shape passives, or a reward passive no card gives | Hothead (fire damage), Tiki Skirt (walk speed), Harvest Basket (Gems), Lucky Straw Hat (boss drops) |
| Epic | a **trick** (a striker or a mark, with what sets it off and its recharge), and a passive | Mutagen Tank, Grave Wraps, Ghillie Legs, Baron's Cape, Frankenhead, Epaulettes, Missile Launcher |
| Legendary | a trick with a big show, and passives | Good Old Days (Red Eye) |
| Mythic | a trick that changes how its wearer plays, and the piece that closes its set | |

### The rules for a trick

- **Something happens on screen every time it goes off**, with its own sound round (a piece stays silent until then).
- **What sets it off varies in a fight or is the player's to choose**: kills, kills in a burst, a crit, a blow taken,
  low health, an ability cast, a landing, walking backwards, standing still, teammates near. Never "when you shoot": a
  player always shoots, so that is a flat bonus with a picture on it.
- **No two pieces do the same thing, and none copies a weapon, an ability or a class move.**
- **It never holds a body still**: it may shove, throw, slow for a moment or hurt.
- **Its damage grows with the run**: a share of the held gun's shot or of the hit that woke it, never a flat 400
  (Good Old Days' is a lot at wave 5 and nothing at wave 40, since the bodies grow 15% a wave).
- **It acts on its own, never on the player's aim**: the player's shots are never steered.
- **One `DamageMultiple` a pulse**, bodies from the spatial hash, and no new Highlight.

## 4. Sets

A set is three pieces of one name, one a slot (`EquipmentCore.SETS`). Today its bonus is one stat. Here **each set's
bonus ties its pieces' tricks together** (the Tyrant's stomp grows its shield back), and each set leans to kinds of
weapon, so a set is a build. Every set is a boss's drop; no bundle holds one.

### 4.1 The accessory

A fourth slot outside every set (the user's, 2026-12-04). A set fills head, torso and legs, so before it a bundle's
piece could only replace a boss's set, never add to it; the accessory goes on over whatever set is worn.

- **Worn on the neck, the back or the waist, never the head**, so it goes with every helmet (the Lich's Phylactery hangs
  round the neck). R6's torso carries the attachments for it (`NeckAttachment`, `BodyBackAttachment`, `WaistCenterAttachment`).
- **Free pieces fill it too**, so Robux never buys a slot play cannot fill: the Hip Pack moves here from the legs, and
  a boss's other accessories come with it. A bundle's accessory sits in the same band as a boss's: a trick for
  flavour, never bigger numbers.
- **It counts for no set**: a set is whole with its three pieces in the head, torso and legs, whatever the accessory.

## 5. The roster

Chances are each player's own roll as the boss dies, as `EquipmentDropsService` rolls today. Numbers are first
guesses, to measure (section 10).

### Everybody's

| Slot | Rarity | Piece | What it does |
| --- | --- | --- | --- |
| Head | Common | **Knight Helmet** | +20 max HP (in, as it is) |

### Every boss: the kind pieces

Every boss drops each at 3%, so any run can roll a piece for the weapon its player likes. One a kind, Survive a Million
Monkeys' Missile Launcher stats on each (without its trick):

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
| Legs | **Snow Boots** | +12% ice damage, chill builds 20% faster (with the Ice Hammer) |
| Head | **Lucky Clover** | +10% boss drop luck |

### The T-Rex (waves 15 and 45): the Tyrant set, melee and shove

| Slot | Rarity | Chance | Piece | What it does |
| --- | --- | --- | --- | --- |
| Torso | Uncommon | 15% | **Knight Shoulders** | 10% less damage taken (in; Rare -> Uncommon, a plain stat the Armor card gives) |
| Accessory | Rare | 10% | **Hip Pack** | kills pay a jackpot twice as often, 4% instead of 2% (in as a Legs piece, +20% kill Gold at Epic, the Greed card's stat; moves to the accessory, 2026-12-04) |
| Head | Epic | 5% | **Rex Skull** (set) | **Roar**: dropping under 30% health, a roar shoves every body within 20 studs 12 studs back, and for 3 s every blow takes half. Recharges after 60 s. +15% shove |
| Torso | Legendary | 3% | **Fossil Plate** (set) | **Bone Shield**: every 20 s a plate of bone grows on the back and takes the next blow whole, then bursts into shards that hit every body within 10 studs. +25 max HP |
| Legs | Mythic | 1% | **Rex Legs** (set, the user's) | **Stomp**: landing from a jump shakes the ground: bodies within 14 studs take 4 times the held gun's shot and are thrown up and back. Every 5 s. +10% walk speed, +15% melee damage |

**The Tyrant set**: every stomp grows the Fossil Plate back if it is gone, and Roar recharges twice as fast.

**The first T-Rex a player beats drops one of its own pieces they do not have for sure** (as every boss's first fall
does), picked by the pieces' chances (so most often the Knight Shoulders or the Hip Pack). Never a kind piece: the
guarantee is the boss's own body.

### The Spider Queen (wave 30): the Brood set, poison and slows

| Slot | Rarity | Chance | Piece | What it does |
| --- | --- | --- | --- | --- |
| Legs | Rare | 10% | **Silk Pouch** | +15% Gems a run pays |
| Legs | Epic | 5% | **Silk Boots** (set) | **Silk Trail**: running lays a web every 4 studs, 2.5 studs wide, for 4 s; a body on one is slowed 40% for 1.5 s. +20% duration |
| Head | Legendary | 3% | **Queen's Fangs** (set, the user's: a mask of her mandibles over the mouth) | **Bite**: a body killed within the Spider Legs' reach (6.5 studs; 2.5 without them) has its head speared off by the nearest leg and brought to the fangs, which swallow it whole, one at a time as each goes down (the body falls headless or bursts as usual): 18 health back and +5% damage for 5 s, up to +30%. Mark: every hit poisons. +15% poison damage |
| Torso | Mythic | 1% | **Spider Legs** (set, the user's: her legs strapped on the back) | six legs out of her thorax down the back **stab the nearest body within their reach (6.5 studs) on their own**, the nearest leg's own blade, a stab every 0.4 s for the held gun's shot; every 20 kills they rear up and **impale** every body within 12 studs at once for 2 times the shot (her Impale, the player's way) |

**The Brood set**: the legs impale every 12 kills, their stabs carry the Fangs' poison, and silk is laid under every body
they impale.

The user's (2026-12-04): **the bite is her execution turned round**, the Spider Legs grab a body already killed and
the Queen's Fangs eat its head; **the legs do the attacking**, as far as they reach ("not an effect": round 2, the legs
made longer); **the legs bring the body to the fangs**, never eaten at a distance; **running lays webs that show the
slow's whole reach**. A poison stack is 0.1% of a body's health a second; the heal, stack and stab share were raised
when the reach fell from 12 to 4.5 and the bites to one at a time (Balance.md section 11).

### The armour packs' sets: removed

The Berserk and Mage sets (the bought Minecraft packs, Mythic, three looks each) are boss drops in the data today,
Berserk from the T-Rex and Mage from the Spider Queen at 2% a piece. **They are removed** (the user's, 2026-12-04), so
each boss drops its own set alone. Done 2026-12-04: their six data files and skins (and so the two bosses' drops of
them), their ids (4 to 9, retired), their models out of `equipment_models.rbxm` (`asset_ids.json`) and their two
entries in `EquipmentCore.SETS` (Models.md section 41).

### The bundles' accessories

One a bundle, each with **a role of its own** (crowd control, damage, sustain, defence: the user's, 2026-12-04), so no
two bundles' pieces do the same job, and each leaning to its bundle's weapon. Mythic, every one new (models, tricks,
sound rounds); numbers are first guesses. Each shows its trick's readiness on the piece.

| Bundle | Role | Piece | Worn | What it does |
| --- | --- | --- | --- | --- |
| Minotaur | defence | **Trophy Belt** | round the waist, the skulls on the side, clear of the Rex Legs' tail and the Silk Boots' abdomen behind | **Trophies**: every 5 melee kills hang a skull on the belt, up to 6 (the user's: six, so the hips match). A blow taken breaks one: the skull takes half the blow and bursts, 10% of the shot to every monster within 10 studs, shoved 10 (the user's, 2026-12-04: a plain halving was underwhelming next to the Phylactery). +10% melee damage |
| Lich | damage | **Phylactery** (the jar a lich keeps its soul in) | a soul lantern floating beside the head, out past the left arm (the user's: not held, not on a chain round the neck) | **Soul Jar**: bodies killed within 15 studs send their souls streaking into the jar (an arcane kill counts twice), filling it on the piece. Full at 20, it spends them: for 4 s soul rays fly from the jar at the bodies round its wearer, a ray every 0.25 s for a third of the held gun's shot. +10% arcane damage |
| Siren | sustain | later (the user's) | | first proposal: a **Shell Necklace** close round the throat, the Headphones' hype turned to sustain: kills under 1.5 s apart build her song, a pearl lit a step; at full song its wearer and the teammates near heal a little every second while it lasts, and the Boombox and the Electric Guitar charge their big move faster |
| the next bundle | crowd control | open | | the War Horn's Call to Arms can come back here: every 25 melee kills the horn blows, and for 6 s melee swings reach 30% wider and shove twice as far |

Left out: the **Crystal Orb** (replaced by a floating wisp, the user's, then by the Phylactery: a wisp does not go with a
lich) and the **Headphones** (a rock star's, not a siren's). **The wisp** waits for a bundle it suits (a forest
spirit's): it floats over the shoulder and attacks bodies with little rays. A healing wisp would copy the Vampire's
Blood Drain (PlanAbilities.md). The Musician set the Headphones came from is dropped too: the Rocker Jacket's Stage
Dive and the Platform Boots' Moonwalk wait for a boss of their own.

## 6. Bundles

### What Survive a Million Monkeys sells (the user's screenshots)

| Bundle | Robux | Holds |
| --- | --- | --- |
| Commander | 599 | Commander (Legendary class), Epaulettes (torso gear, exclusive), Field Marshal (title, exclusive), 2,000 medals |
| Gunslinger | 899 | Outlaw class, Dead Man's Hand (Legendary revolver), 50,000 Gems |
| Pyromaniac | 949 ("save 55%") | Phoenix (Legendary pistol, exclusive), Hothead (head gear, exclusive), Flame Emperor (title, exclusive), Pyromaniac class (Epic), Flamethrower (tier 4 Rare weapon) |

So a bundle there is **a class, one or two weapons, one piece of gear, a title and some currency, for 599 to 949**, its
exclusive things tagged as such. 50,000 Gems there is about two and a half runs to wave 30.

### Ours

| Bundle | Robux | Class | Weapons | Accessory | Also |
| --- | --- | --- | --- | --- | --- |
| **Minotaur** | 849 | Minotaur (new) | **Double Axe** (new, below) | Trophy Belt | Gems |
| **Lich** | 899 | Lich (new) | **Skull Staff** (new, tier 4 Mythic; the Eye Book until 2026-12-05) | Phylactery | Gems |
| **Gargoyle** | open (799 stands in) | Gargoyle (built, Epic) | **Boulder** (tier 3 Mythic, 2026-12-07: a bundle's weapon sits by its class's rarity, PlanWeapons.md; built and in the game the same day) | open | Gems (2,000) |
| **Siren** | 949 | Siren (new) | Boombox (tier 2 Legendary), Electric Guitar (tier 3 Mythic) | later | Gems |

- **Each also holds its class's movement** (the user's, 2026-12-09: the look seen the most sells it): Glide, Wing Flight
  with the Stone Wings, Broom Ride, and the Minotaur's and Mandrake's to build (PlanCosmetics.md section 8).
- **Priced inside Survive a Million Monkeys' band** (599 to 949), now each holds one piece as theirs do: the
  Siren, with two weapons, at the Pyromaniac's 949; one weapon less, 50 less.
- **Gems in each: about 2,000**, two and a half runs to wave 30 at section 9's rate, the share theirs gives.
- **The bundle is a monster, and its class is made for it** (the user's, 2026-12-04: the names were Berserker, Mage
  and Musician; Orc and Witch were less cool, Skeleton read as a low-rarity class). The Minotaur's and the Lich's
  kits are designed (2026-12-04, PlanAbilities.md: the Minotaur Legendary, the Lich Mythic, each with a passive); the Siren's is still the user's
  to design. The Werewolf, Ghost and Vampire go to Gems or a boss (section 8).
- **No titles** (the user's, 2026-12-04).
- **A bundle holds an accessory, never a set** (section 4.1): its accessory is no stronger than a boss's, and its
  weapons have free twins (section 7), so Robux buys a theme and a look, never more than play can get.
- The Survivor bundle (Human, which everybody has) is to be sorted out later.

**The Double Axe** (the Minotaur's, bundle only, tier 4 Mythic beside the Eye Book: the user's, 2026-12-04, from tier 3
Legendary): a two-handed, double-bladed axe swung through a combo, a full sweep to the left, one to the right, left,
right, then an overhead slam forward (the user's), each sweep cutting every body across the whole front and the slam
bursting ahead and tearing a fissure on through the crowd, **harder the lower its wearer's health** (up to 1.5 times at
a fifth of it, twice until 2026-12-06: Ballarc's Berserker augment as a weapon), each kill healing a little. A melee that pays for standing in the
crowd and hurt; no other weapon reads its holder's health.
**In the game, 2026-12-04** (Models.md 38, VFX.md 64, Animations.md 31, Viewmodel.md 20, Balance.md section 3: 6.63,
the top of tier 4 (6.78 until the nerf of 2026-12-06); 200 a sweep every 0.5 s on every body within 34 studs and 70 degrees either side (90 until 2026-12-06), a shove of 2.5; the
slam every 5th at 3 times, 11 studs round a point 4 ahead and a fissure 3.5 wide to 46 studs, a shove of 7; up to 1.5 times
at a fifth of its holder's health (twice until 2026-12-06), 1.5% of their health back a kill (six a swing at most), 616 a second into a boss at
full health, 27,000 Gems as its worth): `TGun.Spell` "Chop" (`WeaponService/Spells/Chop` on `AxeCore`), `Bundle`
"Minotaur", Hold "Axe" (`AxeController`, `axeMotion`, the body's turn through `BodyPoseController.SwingOf`), drawn by
`axeFx`. Its templates (`axe_effects.luau`) are in both places, saved (2026-12-05);
silent until its sound round. The shooting range deals it at the gun's damage alone (no rage, no heal), as every range
shot.

**The Skull Staff** (the Lich's, bundle only, tier 4 Mythic: the user's, 2026-12-05, "at the same level as the double
axe that is already a powerful beast"): every cast three flaming skulls hunt bodies near the aim, three bites each;
every 6th the Death's Head, a giant skull that chomps slowly down the aim and bursts into eight more. Scored to the
Double Axe's 6.63, Arcane for the Phylactery. PlanWeapons.md section 3, tier 4, has the whole design. The Eye Book
leaves the bundle for Gems and is the tier's free Mythic. **In the game, 2026-12-06** (6.69, 604 a second into a boss):
`ShopCore`'s Lich bundle gives it in the Eye Book's place, the shop's hero card carries it (`ShopController/Stage`:
planted at the side, skulls flying out of its jaws in the Move look), and the store icons are drawn again over the staff
(`Assets/ui/store/make.py`'s `lich`): drawn, not yet uploaded to the game pass and its gift product.

**The Arsenal Bundle** (599 R$, `ShopCore`): the Multi Pistol, the Auto Shotgun, the Grenade Launcher and the
**Harpoon Gun** (tier 4 Epic, new, 2026-12-05; in the game and in `ShopCore`'s bundle 2026-12-06) in place of the
Laser Cannon, so the bundle tops out at an Epic. Its guns stay on Gems too: a shortcut, not a lock.

**The Tornado Fist's pack** (2026-12-05): a pack holding that one weapon, a tier 4 Mythic sold for Robux and nowhere
else, with the Eye Book as its free twin. Its price and anything else in it are open (section 12).

## 7. Weapons: where each comes from, and the ladder

**The rule**: every tier keeps a weapon at every rarity a free player can get. A weapon a bundle keeps has a **free
twin** of its tier and rarity, scored in the same band (Balance.md section 3), never under it. A bundle weapon that is
an extra at a rarity whose hole another bundle weapon already leaves (the Double Axe, beside the Eye Book) needs no second
twin: the one free twin fills the tier's Mythic.

| Tier | Common (free) | Uncommon (Gems) | Rare | Epic | Legendary | Mythic |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Pistol | UZI, Revolver | Multi Pistol | Fireball (the free twin), **Potion Flask (the Witch Bundle's; out of the Starter Pack 2026-12-09)**; Flare Gun (Plus members') | Hand Crossbow | Spatula |
| 2 | Double Barrel | SMG, Pump Shotgun | Auto Shotgun | Whip | **Boombox (Siren)** / free twin | Dice Cup (the free twin), **Frog Launcher (Mandrake, planned 2026-12-08)** |
| 3 | Assault Rifle | AK-47, SCAR, Sniper | Grenade Launcher | Freeze Ray (the Poison Flask went to tier 1, 2026-12-08) | Lightning Staff | **Electric Guitar (Siren)** / free twin, **Boulder (Gargoyle)**: with both bundle-only, the free twin must be built (the Prism Gun) |
| 4 | Minigun | Heavy Sniper, Machine Gun | Rocket Launcher | Harpoon Gun (also the Arsenal's); Ice Hammer (planned, open beside it) | Laser Cannon | Eye Book (the free one), **Double Axe (Minotaur)**, **Skull Staff (Lich)**, **Tornado Fist (its own pack)**, **Shark Launcher (its own bundle, 2026-12-07)** |

The rest stay on Gems, some also in a bundle or a day's reward as a shortcut (the Revolver in the Starter Pack, four
in the Arsenal Bundle (the Harpoon Gun in the Laser Cannon's place since 2026-12-05), the Heavy Sniper in the Survivor Bundle).

**The free twins** (the user picks them later; recommended from PlanWeapons.md section 5):

| Hole | Taken by | Recommended | Other picks |
| --- | --- | --- | --- |
| Tier 2 Legendary | Boombox | **Moon Dagger**: thrown like a boomerang, cuts the line out and again on the way back (`lunar_crescent_dagger`) | Saw Launcher |
| Tier 3 Mythic | Electric Guitar | **Prism Gun**: a beam that splits into a rainbow fan at the first body it hits | Shrink Ray |
| Tier 4 Mythic | Double Axe, Skull Staff, Tornado Fist | **the Eye Book**, on Gems since the Lich bundle took the Skull Staff (2026-12-05); the Ghost Katana was recommended before | |
| Tier 4 Epic | none: the Harpoon Gun is on Gems as well as in the Arsenal | the Ice Hammer, beside it or not (section 12) | |

**In the code**: a gun gets `Bundle: string?` (later `Drop`). A bundle's gun keeps its `Price` as its worth (the tier's
order, the bundle's saving), the weapons screen shows the bundle in its place (Survive a Million Monkeys draws such a
gun locked, with its bundle's mark), `LoadoutService` refuses to sell it, and the daily rewards leave it out.

## 8. Classes: where each comes from

| Class | From |
| --- | --- |
| Human | everybody's |
| Zombie | Gems: the zombies are the waves every player fights, the first class to work toward |
| Werewolf, Ghost, Vampire | Gems, or a boss's drop (bitten) |
| Minotaur | the Minotaur bundle |
| Lich | the Lich bundle |
| Siren | the Siren bundle |
| later classes | Gems, or a boss's drop (bitten), with the promise below |

A class has no Gems price yet (`ShopCore.GemsWorth` says so). A bundle's class is a side step, never stronger than a
Gems one, as its weapons are.

## 9. Gems

### Where they stand

A run to wave 30, extracted, pays 134 Gems (2 a wave, 20 a boss, +20% a boss for extracting) in about 29 minutes
(Balance.md section 9's waves and bosses, with 9 s of countdown and cards between waves): **282 Gems an hour**.

| | Survive a Million Monkeys (the user's numbers) | Here today |
| --- | --- | --- |
| A run to wave 30 | about 20,000 Gems | 134 |
| Tier 1 specials | 2,500 to 45,000: under 1 to 2 runs | 1,200 to 2,000: 9 to 15 runs |
| Tier 2 | 20,000 to 50,000: 1 to 2.5 runs | 3,400 to 4,500: 25 to 34 runs |
| Tier 3 | 45,000 to 90,000: 2 to 4.5 runs | 8,000 to 14,000: 60 to 104 runs |
| Tier 4 | 250,000 to 450,000: 12.5 to 22.5 runs | 16,000 to 26,000: 119 to 194 runs (57 to 92 hours) |

Ours takes about ten to twenty-five times as many runs as theirs, before Gems spent on anything else (gun and ability levels, the
Mutation Lab).

### The recommendation

- **Gems stay small numbers; the run pays three times what it does** (`RoundCore` `ROUND_GEMS` 2 -> 6,
  `BOSS_ROUND_GEMS` 20 -> 60): 403 a run to wave 30, extracted.
- **A level road pays about as much again**: every level a prize (Gems, an equipment roll, a gun at the milestones,
  a skin), like a battlepass's free track; a paid track of fixed prizes can come later (never random prizes for Robux).
  XP is 4% of a level a wave, so a level is about a run to wave 25.
- Together, about 800 Gems a run, and the ladder in runs to wave 30:

  | | Runs | Hours |
  | --- | --- | --- |
  | Tier 1 Mythic (2,000) | 2.5 | 1.2 |
  | Tier 2 Mythic (4,500) | 5.6 | 2.7 |
  | Tier 3 Mythic (14,000) | 17 | 8 |
  | Tier 4 Mythic (26,000) | 32 | 15 |

  One and a half to four times Survive a Million Monkeys' runs (tier 3 the steepest), the top a few weeks of play, and the first specials in the
  first session.
- **What else is priced in Gems moves with it**: the gun and ability levels (`LoadoutCore.LevelCost`), the Gem packs
  (2,500 for 99 R$ is about three runs then), the daily rewards and quests. A lune tool (`tools/lune/gems.luau`) that
  adds up a week of play (runs, quests, daily rewards, the road) and prints when each step of the ladder is reached
  would say it before any number moves.

## 10. Balance

- **Equipment is not in the tools.** `guns.luau` and `run.luau` count no piece (Balance.md section 6). Before the
  numbers above go in, `run.luau` takes a worn outfit as it takes a hand of cards, and each boss fight is timed with a
  whole Mythic set on: it must not drop to about a minute (Balance.md section 9, step 4).
- **The kind and shape passives move each weapon's score**: run `guns.luau` with each set's passives on, so no set
  lifts a weapon past its tier's next starter by more than the whole set's share (+30% at most).
- **A bundle weapon and its twin** are placed in their tier's band with `guns.luau` like every special.

## 11. What is built, and what is left

**Built on 2026-12-03** (the ground; no new piece, bundle or weapon yet):

- **Gems x3**: `RoundCore` `ROUND_GEMS` 2 -> 6, `BOSS_ROUND_GEMS` 20 -> 60.
- **Passives**: `PassivesCore` (every passive, how a row writes it, the kinds' damage passives, the cards' passives);
  the server's `Game/Server/Utils/passives` sums cards, potions, equipment and the console's into one number a passive,
  and every service reads it there: Damage (EnemiesService), Max Health and Regeneration (CharacterService), Lifesteal
  (UpgradesService), Fire Rate (WeaponService), Haste, Discount and Ultimate Charge (AbilityService), Kill Gold and
  Jackpot Chance (RoundService), Gems (EconomyService), Boss Damage (EnemiesService, on each boss's own figure), Drop
  Luck (EquipmentDropsService). The client adds what it wears to its own fire rate, walk speed, ability prices,
  cooldowns and ultimate (Walk Speed is the client's alone, as the Speed card is). `TEquipmentStat` is a passive's
  name; equipment rows are written by `PassivesCore.Text`. Armor is left as it was (the card and the equipment
  multiply, each capped as before).
- **Damage kinds**: `TGun.Kinds` on every gun (section 2.1's table).
- **A weapon as its holder holds it**: `PassivesCore.Shape` lays the holder's kind damage, area, pierce, pellets,
  shove, shot speed, durations, big-move charge, crits and marks on the gun's record. The server shapes every shot
  (WeaponService, and the lobby's range) by what the shooter wears (`EquipmentService.WornOf`), every client shapes it
  the same way from what each player wears (`Utils/wornEquipment`, fed by `Equipment.Worn`, which now also carries
  the pieces worn and not shown). Crits read `GunsCore.CritChance` / `CritMultiplier`. A part of a second kind (the
  Fireball's splash, the Electric Guitar's pyro, the Hand Crossbow's blow) takes its own kind's damage.
  The spells' own numbers follow it too, on the server, the range and every client: each Core function that reads a
  reach, a big move's count, a shove or a slow takes the shaped gun (Area: the Spatula's sector, flip, bowl and
  landing, the Whip's sweet spot, the dice's blows, the Electric Guitar's cone, the Eye Book's eye and hole; Charge:
  the flip, the drop, the lucky throw, the pyro, the hole, the thunder strike; Shove; Duration: the Boombox's slow).
  Each model's charge meter counts to the shaped count on its own cells. The Dice Cup's mega throw stays every sixth
  lucky one (`DiceCore.MegaEvery`), so Charge brings it six times as many throws sooner as the lucky throw.
  The weapons screen's ? says each special's big move and durations as the player's worn pieces make them
  (`WeaponsController/Specials.Worn`, worked out as the screen opens; `DetailParts.Explain` measures words that change).
- **Debuffs**: `DebuffsService` and `DebuffsCore` (Burn, Poison, Chill to Brittle and its shatter, Shock and its
  strike, Curse, Execute; Slow was in), laid by a weapon's marks (`TGun.Marks`, a piece's `TEquipment.Marks` by kind)
  through `WeaponService/Hit` after the blow, ticks batched by caster and figure, extra damage taken through
  `Components.Vulnerable` (EnemiesService gives every multiplied body its own figure: foam, debuffs, bosses).
  `DebuffsController` tints each body's own Highlight (`EnemiesController.SetTint`) and draws a shock's arcs. No weapon
  sets a debuff by itself yet: that is content, with a balance round each.
- **Drops**: each player's fights counted by boss (`TProfile.BossFights`); each boss's first fall drops one of its own
  pieces for sure (by their chances); a boss's Mythics drop for sure by the 60th fight; Drop Luck multiplies every
  chance.
- **Shop**: a bundle can hold equipment (`TContent` kind `Equipment`, granted in `ShopService`; `EquipmentService` sends
  the new piece whenever a profile change gives one). `TGun.Bundle`: never sold for Gems (`LoadoutService`), warned if
  named as a day's prize.
- **Console**: `passive <name> <value> [who]` adds to a passive in a match (it shapes the weapons on the server only:
  other clients draw what is worn), `debuff <name> [strength] [radius]` lays one on the bodies round you.

**Modelled on 2026-12-03** (source files and previews only: not uploaded, no data files): the T-Rex's three set
pieces, Rex Skull, Fossil Plate and Rex Legs (`Assets/models/Equipment/blocky/make_rex.py`, Models.md section 36). The
Rex Legs carry a pelvis and a short tail on the waist; the Rex Skull is a hood of the boss's whole skull, the face
between its jaws.

**Modelled on 2026-12-04** (source files and previews only: not uploaded, no data files, no tricks): the Spider
Queen's three set pieces (`Assets/models/Equipment/blocky/make_brood.py`, Models.md section 37). What the models
are, where they differ from section 5's first words:

- **Queen's Fangs**: not a mask. Her jawbone under the wearer's mouth, hinged on the sides of the head, a chelicera
  and a steel fang under each arm (the user's pick of two; the one with her eyes too was dropped, and her whole face
  as a mask and her head as a hood were sent back before it).
- **Spider Legs**: her thorax down the small of the back, **six** legs (a pair over the shoulders, a pair behind the arms, a pair down to the ground), and one of her
  eggs held on the chest. The trick's text in section 5 still says four legs.
- **Silk Boots**: silk wound round the foot and shin, her knee and its tower on the wearer's, and her abdomen out
  behind the waist as the Rex's tail goes out (moved from the Spider Legs, 2026-12-04: the torso has the most; the set
  worn whole is the same to the pixel). No blade: the blades are the back's.
- The Silk Pouch has no model yet.

**Built on 2026-12-04, on the user's word ("upload the Spider Queen equipment with all its effects and animations")**:
the Brood set into the game. Its three models cut into moving parts (each leg a thigh and a shin, the abdomen on its
stem, each chelicera and fang on a hinge) with joint frames and limits checked (Models.md 37), uploaded with a glow
mask each (her red; the Fangs' steel, heated red as they feed), `equipment_models.rbxm` rebuilt. Data
`Data/Equipment/QueensFangs` (Legendary, 3%, +15% poison damage, every kind's hits poison), `SpiderLegs` (Mythic, 1%),
`SilkBoots` (Epic, 5%, +20% duration), all the Spider Queen's; the Brood in `EquipmentCore.SETS`. Their tricks in
`TricksCore` (`Impale`, `Bite`, `SilkTrail`, the set's tie), one kind module a side each, played in a match
(`tricksArena`: the nearest body, one-body blows with a mark, slows, heals, the bite's damage stack through
`passives.SetTrick`, every death fed to the tricks) and in the range (`RangeService.NearestDummy`, `StrikeDummy`,
`OnDummyKilled`). The impale's blow lands on the legs' slam, 0.42 s after they rear. The motion is Animations.md 30, the
effects VFX.md 63 and `Assets/effects/brood/README.md`; the bite takes the ragdoll over in a match
(`EnemiesController.TakeCorpse`). Silent until a listening round. Not playtested in a match (the Game place's Studio was
not connected); played in the lobby's range. The Silk Pouch has no model and is not in. Shown in no first person: the
pieces are hidden with the body there. **Round 2 the same day** (the user: the legs attack, webs show the slow, the
legs bring the body): the Spider Legs remade longer and re-uploaded, each leg's strike solved through its own joints
where the build's reach map holds it clear, the bite carried by the legs (the ragdoll, in the range too), webs in
place of the trail; played in the lobby's range through the player's path.

**Built on 2026-12-04, on the user's word ("Add the phylactery of the lich and the thropy belt of the minotaur
accessories with their effects and animations")**: both bundles' accessories, models from an earlier session
(`make_phylactery.py`, `make_trophy.py`). Data `Data/Equipment/Phylactery` and `TrophyBelt` (Accessory, Mythic, no Drop:
the bundles are not in the shop; `gear give` gives them). Their tricks in `TricksCore` (`SoulJar`, `Trophies`, FIRED 11
to 18), one kind module a side each; a kill counts as arcane or melee by the Tool its wearer holds as it lands. The
belt's skull is met by a blow after the Bone Shield and before the Roar (GUARD_ORDER). Console: `trick jar`, `trick
trophy`. Motion Animations.md 32, effects VFX.md 65 and `Assets/effects/accessories`, glow masks and export Models.md
39. Uploaded the same day on the user's word ("upload"); played in the lobby's range by probe with the real meshes
(the tricks' server side, every client event, the lantern's float, lid, fire and skull, the skulls shown and broken, no
error); filmed in ror with the export's meshes. The effects are pasted into the Lobby's Studio only (unsaved): the Game
place still needs `Assets/effects/accessories/accessory_effects.luau`. The Phylactery's six sounds shipped the same day
(Sounds.md, "The Phylactery's Soul Jar"); the belt is silent until its listening round. Not balanced (`run.luau` wears no accessory). Round 2 the same day: the Trophy Belt's broken skull also bursts (10% of the shot to everything
within 10 studs, shoved 10: the user's 5 to 10%), the rays are beams built as the Laser Cannon's, the lantern no longer
shakes (it trembled when full, and out of play it is drawn full) and follows the body round an arc, and the trick words
give shares as percentages.

**Left:**

1. **Tricks**: the Tyrant set's three are built (2026-12-03): `TEquipment.Trick`, numbers and words in `TricksCore`,
   one kind module a trick on each side (`EquipmentTricksService/Tricks`, `EquipmentTricksController/Tricks`), blows
   softened through `CharacterService.AddGuard`, the set's tie (stomps regrow the shield, the roar recharges in half
   the time) in the service's init, effects `Assets/effects/tyrant`. They play in a match and in the lobby's shooting range
   (each place hands the service its field: `Game/Server/Utils/tricksArena`, `RangeTricksService`, whose three biters,
   dummies past the counter, strike at whoever comes up to them so the shield and the roar can be tried). Not balanced (`guns.luau`, `run.luau` count no
   trick), silent until a sound round. The Brood's three are built (2026-12-04, above). Every other piece's trick is still to build.
   2026-12-04: the Bone Shield's bubble measured round the posed body (8.05 across, VFX.md 62); the stomp's readiness
   shown on the legs (dark and filling, then a glint, a bright breathing crystal and motes; charged in the air); and
   the set moves (`EquipmentWearController/Joints`, Animations.md 29: the tail sways, lags turns, is slammed by
   landings and lashed by the roar, the jaw drops for the roar). The tail's bones and the jaw are meshes of their own
   on joints (Models.md 36, "Moving parts"), uploaded 2026-12-04. The roar plays on the body too (`roarPose`: the chest
   back, the head rearing and shaking, the jaw easing open, the breath out of the jaws), and every trick's rings end
   at what it deals (VFX.md 62). The `StompReady` cue joins the listening round's list.
2. **Content**: the pieces of section 5, the kind pieces on every boss (a `Drop` for any boss), the bundles and
   their classes, the free twins, the Berserk and Mage sets removed (section 5), their models
   (Models.md section 22, the gun kit) and sound rounds.
3. **The weapons screen** shows a bundle gun's bundle in place of a price, locked; **the equipment screen** lights a
   row that helps a gun in the loadout and writes a piece's marks and trick.
4. **Gems**: `tools/lune/gems.luau` and the level road (section 9).
5. **The tools**: `guns.luau` with passives in its overrides file. `run.luau` wears a boss's whole set since
   2026-12-04 (`lune run tools/lune/run.luau "$PWD" 1 45 Tyrant|Brood`; `tools/lune/worn.luau` plays its tricks in
   `crowd.luau`'s waves, adds them on a boss, and counts the player's health, heals and downs). The Brood is played on
   section 5's numbers, with the impale's share (2) and the poison's strength (0.001) set by it; one piece alone is not
   modelled yet.
6. ~~**The accessory slot**~~: built 2026-12-04. `"Accessory"` in `TEquipmentSlot` and the last of
   `EquipmentCore.SLOTS` (the wire's slot numbers and bits run on it as they were); `EquipmentCore.SET_SLOTS` (head,
   torso, legs) is what `WholeSet` and the info panel's set count read, so an accessory never breaks a set; the Hip
   Pack is an Accessory. The equipment page: a fourth slot in WEARING and COSMETICS (WEARING over the grid's
   ITEMS row, four 140 x 114 slots 22 apart down to the skin row, `Stage.luau`), the info panel's slot glyphs the
   same marks (`Info.luau`), and the grid's five filter tabs as marks
   (`Grid`, `OpenHelmet`, `Chestplate`, `Greaves`, `Amulet`, tinted as the words were). Rendered in rur and swept;
   played in Studio by the user.

## 12. The user's calls still open

1. ~~The bundles' classes~~: each bundle is a monster with a class made for it, Minotaur, Lich and Siren
   (2026-12-04). The Minotaur's and the Lich's abilities are designed (2026-12-04, PlanAbilities.md); the Siren's
   (later).
2. The free twins (later).
3. The Survivor bundle (later).
4. ~~Titles~~: none (2026-12-04).
5. Which free pieces join the Hip Pack in the accessory (the Lucky Clover, the Silk Pouch, the kind pieces).
6. The Siren's accessory (later).
7. The Tornado Fist's pack: its price and whether anything else comes with it (2026-12-05).
8. Tier 4's Epic: the Harpoon Gun alone, or the Ice Hammer beside it (2026-12-05).
9. ~~Two staffs in tier 4~~: the tornado is a gauntlet with a tornado round the forearm, the Tornado Fist (2026-12-05).
10. ~~The Shark Launcher's bundle~~: a gamepass of its own, 799 R$, the Shark Launcher and 5,000 Gems (the user's pick,
    2026-12-08), `ShopCore`'s `SharkLauncher`, on its own card at the top of FEATURED (UI.md, the Shark Launcher's
    card): game pass 2113346669 and its gift product 3741498231, both 799 R$ and on sale, created 2026-12-08 through
    Open Cloud with `Assets/ui/store/pass_shark_launcher.png` / `gift_shark_launcher.png`.

Found in a lobby playtest on 2026-12-04, not changed: the Hip Pack, now in the Accessory slot, is worn with the Rex
Legs, and both hang off `WaistCenterAttachment` (the pack's belt and the Rex pelvis in one place): not looked at.

Found while reading, not changed: the Survivor and Arsenal bundles' descriptions still name the old guns (M107,
SPAS-12, Dragunov, M249 SAW) where they give the Heavy Sniper, Pump Shotgun, Sniper and Machine Gun.
