# Enemy families, types and looks (plan)

How the horde grows without growing in number: each boss brings a family of monsters of its own, each family has
types of its own, and the basic of each family comes in several looks. Planned with the user on 2026-12-13, after the
zombie's five designs (Models.md 92) and the mummy's (Models.md 93). The cap stays 255 alive (CLAUDE.md, Enemies and
navigation): everything here is variety, never count. **In the game since 2026-12-14: the mummies, in place of the zombies** (Models.md 101: the four base types on the zombies' ids and numbers, the five uniques with their own rules, the treasure bodies as gold and crystal mummies; the Heavy is off until its form is built). **Built before that:** the zombie's and the mummy's five looks and the mummies' three
other types (Models.md 94) and the mummies' Fast, the bronze tomb cat (Models.md 95), and their AoE, the crocodile brute (Models.md 96: built at 1.25x, with a tail the
table below does not ask for), and their Exploding, the red clay statue (Models.md 97: its eyes and cracks burn orange-yellow, not the
family's turquoise; a chip off a shoulder and a foot the table below does not ask for), and their Falcon Diver (Models.md 98: with a tail the table does not ask for), and their Stone Colossus (Models.md 99: built at 2x as a miniboss, the user's call), are in Blockbench, not uploaded.

## 1. The rules

- **A look is not a type.** A basic's five designs are looks of the one type: one data record, one Index entry, one
  kill count, one name. Only its model changes.
- **The outline tells the type, the details tell the look.** Looks of a type change only details (clothes, a hole, a
  lost arm, a hat) and keep the type's size, skin colour and walk, so from across the map they read as one thing.
- **A special type differs from its family's basic in at least two of: size and shape, colour, motion**, so it can be
  picked out of a crowd of 200.
- **The families must not look alike either**: each has its own materials and palette (section 3), checked side by
  side before a first showing.
- **Every family has the four base types, then uniques of its own** (the user, 2026-12-13): the Basic (the one with
  looks), the Fast, the AoE (muscled) and the Exploding, each in its family's look, doing what the same type does in
  every family; then three or four types only that family has (section 4).
- **A form is not a type either: it is one change any type can come with** (the user, 2026-12-13): Heavy, Armoured,
  Toxic, Fire, Volatile, Frenzied, Banner Bearer (section 4, "Forms"). A form keeps its type's design and changes one
  thing about it, with a tell of its own and an answer of its own; a Heavy Mummy is a Mummy's look built big, a Heavy
  Guard the Guard. Heavy replaced the fat Heavy each family had.
- **A form's tell is a piece, paint or motion, never a tint**: an enemy's Highlight is its hit flash and its debuffs'
  tint (`EnemiesController`'s `SetTint`), and nothing else may use a Highlight.
- **A base type keeps its tell in every family**, so a player who learned the zombies reads the mummies at once:
  the Fast is small and runs leaning low, the AoE has huge forearms and fists, the Exploding is red; a heavy of
  anything is the same thing, half as big again. The family's palette and materials are everything else.
- **A bigger or smaller body is built at its size, never scaled** (`ScaleTo`, a grown `CollisionSize`): a scaled
  body's pixels come out coarser or finer than the one size, 8 a stud as the game draws it (Models.md 90). The
  generator builds a heavy's and the Fast's parts at their own size and paints them at 8 a stud, so a heavy is one
  more mesh and texture per look, not the small one grown in the game.
- **Every type has one clear answer for the player** (flank it, kill it first, do not kill it near you, step out of
  the circle). A type with no answer is a reskin and is not added.
- **A unique is told by where it is and how it moves, not by what it wears** (the user, 2026-12-14: "all the mummies
  are kinda the same"). From where a player shoots, a mask, a beak or a robe's colour is gone; what reads is a body
  in another place than the crowd: above it, behind it, bursting out of it, going against it. The mummies' first
  uniques passed the "two of size, colour, motion" rule on paper with head details and read as one more mummy; only
  the big Colossus, the small fast cat and the red statue with a walk of its own stood out. Each family's uniques
  take different places in the crowd (the mummies' in section 4).
- **A family's types have clips of their own** (the mummies', 2026-12-14: Animations.md 55, a set a type, the Mummy's
  five looks sharing one). They slide bones as well as turn them, so a set is baked at its body's size (a heavy's at
  1.5) and is not the zombies' shared rotations-only set; a blow not at 0.6 s needs `ClipImpact`. Uploaded and in
  the game (Models.md 101).
- **Horde enemies are R6** (but most of the Infested, the user's, 2026-12-22: section 4; few bones by weights) (Models.md 92, Textures.md 4): R6's parts at R6's size, six bones, the shared clips. A
  family's own parts (legs on a back, an egg sac, a shield) are fixed pieces riding an R6 bone: they cost triangles
  (inside the 1,000), never bones. This is why real spiders are not a horde family: a spider's cost in a swarm is its
  leg bones and their clip on every body.

## 2. Looks in the game and the Index

- **In the game:** the type's data names several models instead of one; the client picks one from the enemy's id
  (id mod the count), so every player sees the same look and nothing new is sent. Each look is its own mesh and
  texture; the clips are shared.
- **In the Index** (the user's call; **the look switcher below was dropped by the user, 2026-12-23: do not build it**): one entry per type. Its picture changes look with **two arrows at its sides and
  a dot a look under it**, the current one lit. No entry, "new" mark or mission per look.

## 3. The families

| Family | Boss | Looks like | Palette |
| --- | --- | --- | --- |
| Zombies | none (in the game now) | grey-green flesh, torn clothes, crystals in holes (Models.md 92) | grey-green |
| Mummies | Skeleton T-Rex | windings proud of the part, gold, scarabs, mouths strapped (Models.md 93); beside them the tomb's statues and animal-headed servants (section 4) | pale cream and gold; the others' own materials (bronze, clay, scales, granite) with the gold kept |
| Infested | Spider Queen | a lost cave expedition taken by her brood: purple chitin plates over the skin, a cluster of eyes sculpted as beads on the head (where the zombie has its brow), mandibles in the jaw slot, two dead spider legs folded on the back as fixed pieces, miner's helmet (lamp in paint) and vest | dark purple, black |
| Scarecrows | the Gardener (Pumpkin Head) | straw men he plants and grows: a stitched burlap sack head (stitches where the zombie has its brow and jaws, eyes and mouth as real holes), straw hat, faded denim overalls with patches, straw carried out of the cuffs and collar as the mummy's loose ends | darker burlap, blue denim, straw yellow |

- Burlap and linen are both beige: the mummies stay pale cream with gold, the scarecrows darker burlap with denim and
  straw, so the two never read alike.
- The Infested and the Scarecrows start from `Assets/models/Enemies/Zombie/zombie.py` as the mummy did (a copy of the
  folder with its own `LOOKS`, `DESIGNS`, builders and painters), five whole designs for the basic.
- The Infested's eyes and mandibles tie them to the Queen and her Spiderlings, so her fight reads as one nest.
- The scarecrows rise out of the soil, which is what Plan.md already wants for every arriving body ("bodies climb out
  of the ground"): for them it is the idea itself.

## 4. The rosters

"(exists)" is an attack kind or debuff the game has (Melee, Explode, Slam, Shockwave, Charge, Dive, Summon, Pounce,
Brood; Burn, Poison, Chill, Shock, Curse); "(new)" is new server code in `enemiesUpdate` / `EnemyAttacksService`.

### The four base types (every family)

What each does is the zombie's today (its data in `Data/Enemies`); a family's copy takes its own name, model and
sounds, and its numbers may grow with where its boss sits in a run. Each is its own Index entry.

| Type | Zombie data | What it does | Its tell in every family | The player's answer |
| --- | --- | --- | --- | --- |
| Basic | `Basic` | the bulk of every horde, five looks | R6 at R6's size | shoot |
| Fast | `Fast` | sprints in, strikes fast | smaller (about 0.85x, built so, never thinned limbs), runs leaning low | shoot it before it lands |
| AoE | `Slammer` | raises both fists and pounds the ground (Slam) | **muscled**: huge forearms and fists, shoulders up, hunched; bigger than a Basic, smaller than a heavy | step out of the ring |
| Exploding | `Exploding` | blows up close | **red**, in bright paint (no glow map on an enemy) | kill it away from you |

### Forms (every type)

Each form changes one thing about whatever type it comes on, at any point of a run, so **a form never asks the player
to change guns** (they cannot in a match): its answer is something done with the gun in hand, where to stand or what
to shoot first.

| Form | What changes | Its tell | The player's answer | Its model |
| --- | --- | --- | --- | --- |
| Heavy | 1.5x big, much more health and damage, slow (below) | size and the slow walk | focus fire, keep away | each look built again at 1.5x |
| Armoured | much tankier and slower, at its type's size and damage | the family's own armour over it: scrap plates on a zombie, gold plates on a mummy, thick chitin on the Infested, nailed boards on a scarecrow | focus fire, it gives time to | each look with its armour pieces |
| Toxic | dies leaving a puddle of Poison (exists) for a few seconds | sickly green swellings in paint | do not stand where it fell | each look's texture painted again, the mesh shared |
| Fire | its hits set the player alight: Burn (exists) on damage | charred black with orange embers in its cracks, in bright paint | keep it off you | each look's texture painted again, the mesh shared |
| Volatile | blows up when killed, hurting monsters and players round it (new: the Exploding's blast on death) | a charge on its back in the family's look: a bundle of dynamite, an oil jar, a swollen gas sac, a firework rocket | kill it far from you, or in a crowd of monsters | each look with the charge on its back |
| Frenzied | at half health it runs and strikes faster (new) | a roar and the run's lean at the switch | finish it, never leave it hurt | none: a sound and the clips sped |
| Banner Bearer | monsters near it move faster (new) | the family's banner on a pole on its back | kill it first | ONE model a family, snapped onto any type at that type's mount (the mummies': Models.md 104, in Blockbench, not uploaded) |

- **The mummies' banner** (Models.md 104, round 2, 2026-12-14): **one model of its own, snapped onto its bearer**
  (the user's: "the flag should go for any type of mummy"), never a variant of each look: a type names only where
  the pole stands on its back (`banner.py`'s `MOUNTS`: the Mummy's five looks, the Guard, the Embalmer, the Priest,
  the cat, the crocodile, the statue and the Falcon have one; the Colossus and the Fossil Guard take no form). A war
  standard twice the body's height (the user's references: a pillager captain's banner, a commander's flag; round
  1's small teal flag "looks goofy"): an ebony pole in a gold socket, a gold bar, a spear's blade on top, and a
  black pall as wide as the chest hung in front of the pole, the tomb's own face on it (a gold brow drawn down over
  two burning eyes), three torn ends. **Not through the body**: the torso is 9.5 pixels deep, so a pole through it
  lies at 45 degrees or flatter and its cloth cannot stand over a crowd.
- **The Banner Bearer is in the game** (2026-12-14; Architecture.md, "The Banner Bearer"): one wave body in 30 of a
  type with a mount (`BannerCore.MOUNTS`, banner.py's), from wave 4, at most 3 at once; the crowd within 18 studs
  walks 1.35 times as fast; the standard drawn on the bearer's Torso each frame, toppling, clattering and fading
  when it dies. Not yet: a sound and an aura of its own for the haste (the hasted bodies show it only by their
  pace), a bounty for the kill, and its Index entry (section 7's "Forms in the Index").
- **A form that is a thing carried is snapped on; a form that is the body changed is built** (proposed from the
  banner): the Banner, the Volatile's charge and maybe the Armoured's plates are models of their own on a mount a
  type names (one model a family, where a variant of each look was about 11); Heavy is the body at another size and
  Toxic and Fire are its paint, so those stay builds. **To write, in the game**: the client places a bearer's
  standard at its Torso bone's place each frame (a bearer that plays no clip: its rest pose), outside the rig's
  model, so it takes no part in the hit flash; it can then have cloth bones and a wave of its own, and fall when its
  bearer dies.
- **One form a body** (proposed): a body is a type with at most one form, so it reads at a glance; a Heavy Volatile is
  an elite for later, if ever.
- **Not on its own type's double**: no Volatile Exploding (the type already blows up), no Heavy Fast (below).
- **Volatile against the Exploding type**: the type is red all over, runs at the player and blows itself up; the form
  keeps its type's colours, carries its charge on its back and blows up only when killed, hurting the monsters too, so
  it is the one a player wants to kill in a crowd. The Exploding Zombie's charge and the mummies' Exploding statue's
  burning crack are on their chests (section 4's tables), never on their backs.

#### The Heavy form

- **What changes:** size, health, damage, walk speed, mass, gold; nothing else. Its numbers are today's Heavy Zombie's
  over the Basic's (`Heavy.luau` against `Basic.luau`: health 6x, damage 2.5x, speed 2/3, mass 4, gold 3.3x), applied
  to whatever type it is a form of, so the tuned Heavy Zombie stays as it plays now as the Basic's heavy.
- **Size: 1.5x**, so every whole number of pixels in the generator's shapes (the round head's two-pixel sides, the
  brow, the bevels) comes out whole or a half the builder rounds, and the parts are painted at 8 a stud as built (a
  heavy has more pixels, never bigger ones). Its reach and `CollisionSize` grow with it.
- **The model:** each look of the type built again at 1.5x by its own generator (`HEAVY = 1.5`), one more mesh and
  texture each (the texture about 2.25x the pixels); the clips are the shared ones (rotations only, so they play at
  any size). A type built holding (the Guard, the Priest) has its held piece and its own clips built at the size too.
- **In the game:** a heavy is its own data record made from its type's (`DataCore`, from the type and the form's
  numbers, `Heavy <type's name>`), so the wire carries a type id as today and nothing new is sent; the client picks its
  look from the enemy's id as the type's does.
- **Every type but the Fast** (the user, 2026-12-13): a heavy Fast would be a Basic's size and lose its one tell.
- **A heavy Exploding blows up wider** (the user, 2026-12-13): its blast's radius grows with its size, 1.5x, and its
  ground warning with it (the warning is the hitbox).
- **The Heavy Zombie in the game now** (`ModelName = "Brute"`, fat and purple) becomes the Basic Zombie's heavy: its
  numbers stay, its model is the five zombie designs built at 1.5x.

### Zombies (no boss: in the game now)

| Type | Look |
| --- | --- |
| Basic Zombie | the five designs (Models.md 92) |
| Fast Zombie | small and lean, a sickly yellow or green skin all over |
| AoE Zombie | muscled, the sleeves torn off the arms |
| Exploding Zombie | red, a charge strapped to its chest or pustules (never a round body: big is the heavies' tell; never a charge on its back: that is the Volatile form's) |

The zombies' uniques are still to plan.

### Mummies (Skeleton T-Rex)

Base types:

**The tomb wakes up, not only its dead** (the user, 2026-12-13): the Mummy is the family's bulk, and round it walk the
tomb's statues, its animal-headed servants and its priests, so a type of this family need not be a mummy. Each is
still R6 at R6's size, keeps its base type's tell, and carries the family's gold (a collar, bands) so the crowd reads
as one place.

| Type | Look |
| --- | --- |
| Mummy | the five designs (Models.md 93) |
| Fast (a bronze tomb cat) | small, a cat's head with tall ears sculpted on the round head, dark bronze gone green at its edges, one gold earring; a tail out of its back just over the hips, where the players' worn tails are, a gold collar and bracelets (built: Models.md 95, at three quarters of R6, where every size is whole pixels); it runs leaning low as every Fast does. Green bronze and small, so it is never taken for the Embalmer's black jackal mask |
| AoE (a crocodile brute) | the jaw pieces carried forward into a long snout (teeth in low relief and paint, never spikes), dark river-green scales with a cream belly, gold bands on its huge forearms, a linen kilt |
| Exploding (a red clay tomb statue, a ushabti) | smooth fired terracotta with no windings; the striped headcloth sculpted over the round head, its two lappets falling onto the chest as the same mesh; the clay cracked with fire showing through in bright orange-yellow paint, widest in one big crack on the chest (the crack is its charge: nothing strapped on, the back left to the Volatile form's oil jar); a gold collar all round the neck and gold wrist bands. Red is its material, and it bursts into shards |

These three replace the first plan's looks (a lean mummy trailing wraps, a mummy with gold-bound forearms, red-soaked
wraps with a jar on the chest: red wraps read as blood, and all three were one more mummy in a crowd of mummies).

Uniques (reworked 2026-12-14 by section 1's "where it is and how it moves", the user's ideas for the Guard's charge,
the flying Falcon and the Priest's cast; each now takes its own place in the crowd):

| Type | Its place | What it does | The player's answer |
| --- | --- | --- | --- |
| Falcon Diver | **above the crowd** | **always flying** (below, "Flying"): circles over the crowd, then dives straight into its target and slams into the ground on a marked circle (Pounce's warning, `AtTarget`, and its knock), lies stunned a moment, flaps back up to its height. A falcon's head and beak on the round head, gold wing pieces fixed along its arms (fixed pieces on the arm bones, no bones of their own), spread as wings in flight | move off the mark, then shoot it while it is down |
| Sarcophagus Guard | **bursting out of it** | carries its lid as a shield in front, taking little damage from the front (new); **charges**: lowers the lid and rushes in a straight line (Charge, exists), knocking players over; a miss skids it past and holds it a moment with its back turned (small new) | sidestep, then shoot its back |
| Cursed Priest | **behind it** | stops at range behind the crowd (new: holding a distance, which the Webber and the Pumpkin Thrower need too), raises its staff over its head and casts a cursed orb from the crystal that arcs onto a marked circle and leaves blue curse fire (a Slam at a distance, exists; the orb is an effect, never on the rig, flown on the warning's clock, the warning still the hitbox; Curse when the player has debuffs) | step out, then push to it |
| Embalmer | **against it** | never chases a player: runs to fallen mummies, kneels, and linen streams from its hands to the body as it rises wrapped again (new) | kill it first |
| Stone Colossus | **over it** | walks slowly and cannot be staggered or knocked back, and every few steps stamps a short shockwave ring round it (Shockwave, exists): "cannot be pushed" alone is a rule no kid sees. A granite pharaoh statue, speckled grey-pink and cracked, under a gold-striped headcloth. **A miniboss** (the user, 2026-12-13: "bigger than a heavy's size, we will treat it like a miniboss"; built at 2x: Models.md 99, with a back pillar, a stone alight in its chest and a chunk of plinth under each foot the plan did not ask for; 2.5x proposed, below, "Sizes") | keep off it, kill what is round it, then focus it |

The base types keep what they do (the same in every family); the crocodile brute may get a heavier, wide-legged walk
of its own.

**In the code since 2026-12-14** (Architecture.md, Enemies and navigation; effects filmed in
`Assets/effects/mummy/preview/`, not yet played in Studio): the Falcon flies and dives, slams, lies stunned 1.6 s and
climbs; the Guard charges down a 26-stud line 5 wide at 26 studs a second (the user: wider and slower than the first 3.4 at 38), knocks players over, shoves the crowd aside, skids
and holds 1.3 s; the Priest holds at 26 studs, gathers the curse on its staff's crystal and casts an orb from it at half its 1.8 s wind-up; the Embalmer holds at 22
studs and walks to graves (its Wrap's reach 18 -> 7, so it winds them where they lie); the Colossus stamps a 10-stud
ring every few steps. **Their clips are made** (2026-12-14, Animations.md 55, round 5: filmed and in Blockbench, not uploaded): the Falcon's
Walk as its flight's beat and Idle as a hover, Dive as a rear then a head-first stoop (its blow at 1.2), Stun (looped)
and TakeOff, and a Spawn that goes up out of the sand; the Guard's Charge (the lid lowered, its blow, the run's start,
at 0.6 of the wind-up), Run (looped) and Skid; the Priest's Cast with its blow as the throw (0.9); the Colossus's Stomp
(its blow at 0.6); the Fossil Guard's own set (Idle, Walk, Attack, Spawn) at its 2x. The Falcon's rest pose still wants
to be its flying one (a far body plays no clip): a mesh rebuild. Sounds for the dive, the charge and the cast are a
round of their own.

#### Flying (the Falcon Diver's, now the Pterodactyl's)

How Last Wave flies its Bee (`../Ballarc/src/Survivors/Server/Utils/flyingEnemiesUpdateServer.luau`, the client's
pitch in `Client/Controllers/Actor/EnemiesController.luau` 808), and what to take:

| Last Wave | Here |
| --- | --- |
| A worker of its own steering freely in 3D straight at the player, pushed up over walls from the grid's next cells | **Not taken**: the Falcon keeps walking the ground flowfield (paths, the layered grid, "no player where enemies cannot follow" untouched) and only its height is its own |
| A cruise height a type (`FlyHeight` 20) plus a spread a body from its id (golden-angle hash, +-9 studs), so the swarm is never one flat sheet | **Taken**: `FlyHeight` on the data (about 8-10 studs: high enough to read over a crowd, low enough to shoot) and a spread from the id, a few studs |
| A slow bob (0.9 Hz, 2.5 studs), each body on its own phase | **Taken**, smaller |
| Orbits its target while cruising, fading as it commits | **Taken**: circles over the crowd until its dive is ready, so it is seen as a flier, never a straight line |
| The dive is a blend down to the player's height inside 22 studs, its hit a touch, no warning | **Not taken**: every blow here is warned and the warning is the hitbox; the dive is Pounce's circle on the target, the Falcon in a steep line onto it |
| The client pitches the body to its climb or fall, smoothed, unsmoothed far off | **Taken** |

- **On the wire:** nothing new. The stream already carries three coordinates; the server keeps the Falcon's feet on the
  floor for the nav as today and lifts what it sends and its hash record by its height, so shots hit it where it is
  drawn (`EnemiesSpatialHash`, never a raycast). The dive, the stun and the climb run on the attack's own clock, which
  the client already has from the warning: down over the warning, `StunSeconds` on the ground, up over a take-off.
- **Its rest pose is the flying one** (wings out, legs trailing): only the nearest bodies animate, and a far Falcon
  with no clip hangs in its rest pose in the air.
- **Clips:** Fly (the wings never stop beating, each joint on its own curve), Dive (wings folded, head first), the
  slam's landing and its stun on the ground, Take-off; a peck stays for a player who walks under it as it climbs.
- **Killed in the air**, its ragdoll falls from its height.
- **To decide:** whether players' ground blows (a slam, a ring) reach a Falcon in the air (proposed: the ones drawn
  as rising, never a floor mark); and a ceiling over its path (a bridge, an arch) brings it down to fit under, from the
  headroom the bake keeps (`ArenaCore.StepTarget` already reads a head's height in the way).

#### The Fossil Guard (the T-Rex's own)

**Replaced by the Long neck** (the user, 2026-12-23 and 24; "The dig gets dinosaurs", below). Out of the game; its files are kept in `Assets/`.

The four guards the T-Rex raises at each quarter of its health (its Summon, holding its shield 25 s) are still the
Mummy's looks with a green glow and a beam (`Data/Enemies/FossilGuard.luau`): a horde body called a guard. **Picked
(the user, 2026-12-14, after asking for one "like the Stone Colossus"): a raptor-headed tomb guardian carved from the
rock the T-Rex's bones came out of.** Its model is built (Models.md 102, 2026-12-14: in Blockbench, not uploaded; round 2, painted as calmly as the mummies; the fossil lies where the statue's own bones would be (its skull the head, ribs round the chest stone, a bone down each arm, the spine out as a tail the list below does not ask for), and its light is the T-Rex's green crystal where the tomb's is turquoise: round 3, the amber and ochre below were sent back as orange against a green boss). The tomb's servants are animal-headed (falcon, jackal, cat, crocodile); its guardian's
animal is a dinosaur, so it belongs to the family and to its boss at once.

- **Look:** a big statue as the Colossus is, told from it by every material: pale khaki limestone (first a warm ochre sandstone; never the
  Colossus's grey-pink granite), a small dinosaur's bones lying in the stone in low relief across the chest and arms,
  a raptor's skull carved as its head (the jaw pieces carried forward as the crocodile's snout is, its teeth in relief
  and paint, never spikes), a stone of the T-Rex's green crystal set in its chest (first written as amber), bright in paint, and the family's gold kept in a collar.
  The beam each ties to the boss leaves the stone, in its colour, so a player follows the beam to the stone.
- **Size:** between a heavy and the Colossus (2x, below), so four of them read as the boss's, never the horde's.
- **Plays as now** (raised, tough, its kills the party's job for a while), on clips of its own built at its size.

#### Sizes

The user, 2026-12-14: the Colossus a little bigger (2.5x), and each bigger mummy a step up, maybe +0.25 a step rather
than +0.5. Two facts set the ladder: **Heavy multiplies its type** (a heavy crocodile is the crocodile times 1.5), so a
crocodile at 2 makes a heavy crocodile 3x, bigger than the miniboss; and the AoE base type is "bigger than a Basic,
smaller than a heavy" in every family. **Picked (the user, 2026-12-14):**

| Body | Now | Proposed | Its heavy |
| --- | --- | --- | --- |
| Tomb cat (Fast) | 0.75 | 0.75 | none |
| Mummy, Guard, Priest, Embalmer, Falcon, statue | 1 | 1 | 1.5 |
| Crocodile brute (AoE) | 1.25 | **1.5** | 2.25 |
| Fossil Guard | 1 (a Mummy) | **2** | none (the boss's) |
| Stone Colossus | 2 | **2.5** | none (a miniboss) |

- The crocodile at 1.5 is a heavy Mummy's size; it is told from one by shape and colour, and the AoE rule becomes "at
  least a heavy Basic's size" for every family. Kept at 1.25 if that reads too close.
- Every size is whole pixels at 8 a stud (R6's 2-stud torso: 24, 32, 40 pixels; the round head's 2-pixel sides: 3,
  4, 5) except a heavy crocodile's head sides (4.5, rounded by the builder).
- **What it costs:** the crocodile and the Colossus built again at their size (never scaled), their clips baked again
  at the size (they slide bones), uploaded again, their `CollisionSize`, reach and Index framings grown; the range's
  tough dummy (the Colossus) with them.
- **Check before building:** a 2.5x body (about 12.5 studs tall, 5 wide) under the maps' arches and through their
  doors. The nav is baked for one body size: a big one must not get stuck where the path says it fits.

Their models (Models.md 94, round 2): the Guard holds its coffin's lid out ahead in both hands, as big as its body,
on a bone of its own (`Shield`, as BeACastleLord's Shield zombie carries its door); the Embalmer wears a jackal's black
mask and carries a roll of linen on its back; the Priest is in a blue robe under a cut stone alight, a staff of
crystals upright in its bound right hand on a bone of its own (`Staff`). **The Guard and the Priest are built holding,
so they do not run the shared clips and are not six bones**: each needs its own Walk, Attack and Spawn and an eighth
bone in the client's rig (section 1's last rule holds for the Embalmer and the basics). All three are R6 at R6's
size; their heavies (a Heavy Guard behind a lid as big as it is) are the same builds at 1.5x, never a scale of these.

### The dig gets dinosaurs: two (2026-12-23; IN THE CODE since 2026-12-24, the Falcon Diver and the Fossil Guard out of the game: Architecture.md, "The dig's two dinosaurs"; `Assets/models/Enemies/Dino/STATUS.md`)

The user: the cave and its enemies are better than the dig's, and "we cannot have something better for the start and something worse for
the late game". The cave stays first (PlanMissions.md, "The roots"); the dig is raised. Its gap is mostly outlines: nearly every
mummy type is an R6 body. The T-Rex gets skeleton dinosaurs with his green crystals, each on a move already in the code:

| Type | Cave | Dig |
| --- | --- | --- |
| Basic | Infested Miner | Mummy |
| Fast | Cave Scorpion | Tomb cat (stays: the user's) |
| Fast | Bent Miner | **Pterodactyl**, for the Falcon: circles, dives, its beak STICKS in the floor a moment |
| Explosive | Burst Tick | Clay statue |
| Armored | Cart Crab | Sarcophagus Guard (stays: the crab's match) |
| Heavy | Rock Worm | Crocodile brute (stays) |
| Miniboss | Nest Walker | Stone Colossus (stays), and beside it the **Long neck**, who is also the T-Rex's guard (below) |
| Magic | Crystal Eye | Cursed Priest (stays) |
| Magic | Web Spinner | Embalmer |

- **Four models were made, two kept** (the user, seeing them: "I don't think things like this work for a swarm, because they need a low poly count they look
  bad when they need to be detailed, I think the pterodactyl looks good, but not the others"). The Triceratops and the Spitter are dropped; the crocodile
  and the Priest stay. A body of the swarm is one simple shape with one idea; a body of many parts needs a boss's triangles, so it has to be rare.
- **The Long neck is the T-Rex's guard and a miniboss of the waves** (the user, 2026-12-23: it replaces the Fossil Guard, "but they should still spawn in the
  waves ... like for example every 5 waves"). It does NOT replace the Stone Colossus. **4 alive at most**, which is why it may have about 3,050 triangles: four of
  them are 22 mummies. It is 12.8 studs tall and 23.7 long, over the Colossus (10.6) and well under the T-Rex (16 and 41): the user took a bigger one for the boss.
- **Its three attacks** (the user's yes; the numbers are a start). The first plan's three (a stamp's ring, a circle, a boulder) were the Colossus's own; the stamp is
  dropped. Nothing pushes it back.

  | Attack | When | What is seen | The player's answer | In the code |
  | --- | --- | --- | --- | --- |
  | **Neck slam** (its main one) | someone in front | rears up, the mane's blades lift, the whole neck comes down in a line about 14 studs long and 5 wide; the head stays stuck about 1 s | sidestep, then shoot it while stuck | a Slam of Shape `Line` (exists; no crowd body uses one yet) |
  | **Tail spin** | someone close | the crystal club swung all the way round, about 11 studs out | run out of the circle | a Slam's circle (exists) |
  | **Boulder** | someone far | bites a rock out of the floor and hurls it with its neck | step off the mark | the Colossus's Throw (`MinRange`, `AtTarget`, `Thrown`; exists); new: one of them throws at a time |

- **In the waves** (proposed numbers): on a schedule, never the weighted draw (`SpawnWeight` stays 0): waves 10, 15, 20 and on, one each time, two from wave 30, in
  the place of one of the wave's bodies. At most 2 alive from the waves, so the T-Rex can always raise at least 2. While he is up its turn waits until he
  falls: beside his guards nobody could tell which ones hold the shield. New: a field of `TEnemy` for the schedule, read where `RoundService` picks a type.
- **As guards**: his Summon raises as many as make four alive (4 with none about), and only the raised ones hold the shield, each tied to him by the green beam.
  **One record, two healths**: the record has the miniboss's (the Colossus's 600 to start), the Summon gives its guards a share of it, so that they have what the
  Fossil Guard has now (90, before the boss's scale) and the fight keeps its length. New: that share on the Summon.
- **The Fossil Guard is gone**, its id taken over, its model and clips kept in `Assets/` only.
- No raptor: it would be the cat again. The Falcon's model is kept (a tomb map later).
- **Both cave missions get every enemy, by wave** (`IntroRound`), never fewer in the first mission: the boards are shared by every map
  and mission, so an easier one would be where records are set. Proposed: Miner 1, Cave Scorpion 3, Burst Tick 4, Cart Crab 5,
  Rock Worm 6, Crystal Eye 7, Bent Miner 9, Web Spinner 10, Nest Walker 15 (**since 2026-12-28 spread to wave 41, the dig's to 50**: Balance.md section 9, "The monsters come in one by one"). For the same reason the two maps are to be about equally hard.
- Proposed: the dig met again for Bravo is at dusk, violet crystals all over it, not the tutorial's sunny one.

### Infested (Spider Queen)

**The roster since 2026-12-22** (the user: "take the shards as what category they should be and the mummies as examples of
their attacks ... not all r6 ... something more terrifying ... they should differ from the mummies so they are not played
vs them exactly the same"). They liked all eight concepts (`Assets/models/Enemies/Infested/concepts/roster.png`) if they
do not run a lot worse than the mummies. So in this family a base type does NOT do the same as in the others, and only
the Miner and the Bent Miner are R6. All are the Queen's materials: bone, red light, steel. The models come first, then
the clips; the state is in that folder's `STATUS.md`.

| Type | Shard | What it does | The player's answer | Model |
| --- | --- | --- | --- | --- |
| Infested Miner | Basic | the bulk of the horde | shoot | five looks, done |
| Cave Scorpion (was the Skull Crawler) | Fast | small packs, zigzags, leaps over the front line at a face (Pounce, exists) | shoot it in the air, step aside | done: four legs, five bones |
| Bent Miner | Fast | scuttles round the crowd, shoots a silk line that drags a player toward the horde (new; the user's yes, 2026-12-23: "I like the bent miner's silk line drag the player towards the horde"; one at a time, any hit on it frees) | dodge the line, shoot it | done: 533 triangles, six bones |
| Burst Tick | Explosive | digs in ahead of a player and waits, still and with no light, as a trap (since 2026-12-31; a glowing mine before) | stay clear, or set it off as monsters pass | done: 629, six bones |
| Cart Crab | Armored | shut in its mine cart it takes little damage; it opens to snap its claw (new) | wait for it to open: WHEN, where the Guard is WHERE | done: 745, nine bones |
| Rock Worm | Heavy | two at a time hunt from under the floor behind a trail of cracking rock, then burst up; the rest stand off and throw rocks (since 2026-12-31) | turn off your run as the rock boils ahead of you, lead it under the crowd: it hurts them too | done: 780, eight bones |
| Nest Walker | Heavy, the miniboss | throws up to four eggs, three Cave Scorpions in each; a player can run under it (since 2026-12-31; its eggs were shot off its back before) | kill it before it has thrown them all | done: 954, eight bones |
| Crystal Eye | Magic | stands over the crowd on four tall legs, stares, fires a straight beam (new) | step out of the line, get behind cover | done: 657, five bones |
| Web Spinner | Magic | hangs from the ceiling, ties threads to monsters near it, which take less damage (new); cave maps only | kill it first: all it holds fall stunned | done: 711, nine bones |

**All nine are in the game since 2026-12-24** (models, clips, moves, effects; the Spider Cave only: `Types/Enums/MapFamilies`). Their numbers are in
`Data/Enemies/<Type>.luau`; a wave's health, damage, Gold and shards are the mummies' to within a few in a hundred at every wave. What each ended up as,
where it differs from the table: the Cave Scorpion's leap really leaves the floor (5 to 6.5 studs) and dies with its warning when shot in the air; the
Bent Miner hauls 4.6 studs a heave, six at most, a runner straight away from it loses 45% of their speed; a Burst Tick is worth its wave's health to
the monsters round it, paid to whoever shot it; the Cart Crab takes 0.12 shut and 1.75 as it opens; the Rock Worm is up at most two blows and never under
more than 7.5 s; the Nest Walker's eggs hold THREE crawlers each and it takes the whole of a blow; the Web Spinner's puppets take
0.35 and it holds only ordinary monsters. At most so many of a type stand at once (`MostAlive`). Not made: a standard of their own (no Banner Bearer comes in the
cave), a Gold and Gem body in this family's look, packs of crawlers.

### Scarecrows (the Gardener)

Base types:

| Type | Look |
| --- | --- |
| Scarecrow | five designs, still to make |
| Fast Scarecrow | small and lean, in crow colours: black with a purple sheen |
| AoE Scarecrow | a big farmhand, heavy arms, slamming a mallet |
| Exploding Scarecrow | a small jack-o'-lantern head lit orange-red in paint, its stem the fuse |

Uniques:

| Type | What it does | The player's answer |
| --- | --- | --- |
| Cart Pusher | shoves a wooden cart that charges in a straight line, knocking players over: Charge (exists). This was the Hay Bale's charge; the bale, then the family's fat Heavy, went with the Heavy form | sidestep |
| Sower | plants seeds that grow into a new scarecrow if left alone: Summon, slowed (small new) | shoot the sprouts |
| Pumpkin Thrower | lobs a lit pumpkin onto a marked circle: a Slam at a distance (exists) | step out |
| *family trait* | straw catches fire and passes Burn to the scarecrows next to it (new) | bring fire guns |

The family trait is tried once to see if it works: a family with a weakness gives a reason to change guns for a map.

## 5. The Gardener comes first

The Pumpkin Head was never reworked: the delivered model (`Assets/PumpkinScene.rbxl`, a dark humanoid with a pumpkin
head and stem, a torn cloak and a sickle; `Assets/models/Bosses/preview/scenes_as_delivered.png`) is flat dark parts,
not the T-Rex's and Spider Queen's pixel paint. Its rework (PlanBosses.md, "Order of work": parts as one-bone meshes,
the pixel paint pass, the 14-stud size check) comes before the scarecrows, so they are designed beside it.

## 6. Going back under: a body stuck behind the crowd comes up again elsewhere

The user, 2026-12-14: Survive a Million Monkeys brings its monkeys on where the crowd is not; at the cap, bodies at the
back of the crowd should dive into the ground and come up again elsewhere, **the same body with the same health**, so
nothing is killed and the wave keeps moving and never reads as a stalemate, and the going under has **each type's
personality, as its Spawn has**.

**In the code** (RoundService's `flowCrowd` over `Utils/crowdFlow`, `EnemiesService.Burrow` and `Resurface`,
`EnemiesController`'s `Tomb.Burrow` and `Tomb.Sink`; measured headless, not played in Studio):

- **Who goes under:** a wave body (never a boss, an event's body, a flier or a type that keeps its distance; only a
  type with `RiseSeconds`) more than 45 studs from every player, no 4 studs nearer its nearest player in 4 s and not
  hurt meanwhile, and either 110 studs off or on a way round that player (of 8, counting the bodies within 90) holding
  8 more than their emptiest way. At most 2 every half second, the farthest first, each taken off its way's count so
  the next is judged on the crowd it leaves: the stream stops on its own once the crowd stands evenly round.
- **Going under:** the server holds it where it stands for `BurrowSeconds` (and 0.5 more), as a body climbing out is
  held, and tells the clients holding it (`Enemies.Burrowed`): sand heaves at its feet (`mummyFx.Rise`), and it plays
  its set's `Burrow` clip if it is among the bodies that animate, or sinks straight down (slow to start, wholly under
  by 80% of `BurrowSeconds`). A body no client holds goes straight to coming up.
- **Coming up:** 35 to 55 studs from its nearest player (nearer than the spawn ring's 60 to 85), the way round them
  holding the fewest bodies, leaning toward where they run (a way straight behind them costs 6 bodies more, wholly
  from 16 studs a second), on a floor that leads to them. It arrives as a spawn does (`Added` with isArriving: its
  Spawn clip, held for its rise), and it is the same entity and id: its health, debuffs and place in its wave's count
  are kept.
- **The wave's own spawns stay as they were** (a random way round a random standing player): spawning them the thin
  way measured no better (below).

**Measured** (`tools/lune/swarm.luau`, 255 Mummies, 60 s, the last 15 read, three seeds each, `FLOW=0` against `FLOW=1`;
"stuck" is more than 45 studs off and no 4 studs nearer in 4 s; `KILL=4` the player killing 4 a second in front of
them, each coming on again a random way on the spawn ring):

| The player | Stuck out of the fight | Within 45 studs | Blows a second | Gone under a second |
| --- | --- | --- | --- | --- |
| standing | 67 -> 44 | 183 -> 199 | 2.4 -> 2.6 | 1.9 |
| standing, 4 kills a second | 47 -> 36 | 156 -> 170 | 1.4 -> 1.4 | 2.2 |
| standing, the crowd from one side (walls) | 66 -> 40 | 184 -> 202 | 2.5 -> 2.9 | 2.0 |
| the same, 4 kills a second | 53 -> 39 | 168 -> 177 | 1.4 -> 1.4 | 2.2 |
| kiting a 30-stud circle at 22 studs a second | 49 -> 36 | 116 -> 118 | 3.7 -> 3.9 | 3.8 |
| the same, 4 kills a second | 40 -> 37 | 114 -> 112 | 1.9 -> 2.0 | 3.9 |
| running back and forth across 120 studs at 16 | 66 -> 58 | 122 -> 123 | 2.3 -> 2.4 | 3.2 |
| the same, 4 kills a second | 60 -> 56 | 116 -> 113 | **1.2 -> 0.8** | 3.3 |

- **Standing is where it pays**: a third of the stuck bodies back in the fight, 14 to 18 more within 45 studs. About
  45 stay stuck there whatever is done: 255 bodies 5 studs apart do not fit within 45 studs of one player, so the
  outer ring always waits, and it stands evenly round (nothing out of balance to move).
- **The one loss, fixed**: a player running back and forth while killing took 0.8 blows a second where 1.2 were
  (every seed): the bodies came up ahead of the run, and the run turned round behind them. They now lean toward the
  run averaged over 2 s, which a run turning back and forth averages out of: 1.17 a second, the other cases as they
  were (standing 199 within 45, kiting 3.8 blows a second).
- One-sidedness and the ways left open round the player did not change: the go-round and the crowd's field already
  wrap a standing player (0.02 to 0.09 one-sided, no way open within 25 studs).

**Tried and dropped:**
- The wave's spawns the thin way, with or without the lean toward the run: no gain once bodies go under, and with the
  player killing, fewer bodies went under and more stayed stuck (standing, 4 kills a second: 48 stuck against 38 with
  random spawns): the thin way fills from the spawns, so nothing is out of balance to move.
- Coming up on the spawn ring (60 to 85): a kiter lost blows (3.7 to 2.9 a second), the bodies arriving after the
  runner had turned away.
- Coming up round where a runner will be in 2 s (along their arc): no gain.
- 4 a pass instead of 2: no clear gain, the swings swinging both ways with the seed.

### The Burrow clips (for the session that makes them)

What the game needs of each set's `Burrow`:

- **Named `Burrow`** in the set's clips, beside its `Spawn`: `EnemiesCore`'s `Named` picks it up with no code change.
  The type's data then says its length in `BurrowSeconds` (`TData`; nil today: `EnemiesCore.BURROW_SECONDS`, 1.2).
- **The root never moves** (the server holds the body still): the body goes down by the clip's own slides, as the
  Spawn climbs it out, and **ends wholly under the floor** (the Spawn's `DEEP`, the torso 5.7 units down, or deeper).
  Once the clip ends the game holds it 1.1 of its heights under until it comes up elsewhere, so a pose left above the
  floor at the end would show for a frame.
- **It starts from whatever was playing** (its Idle, or its Walk: it was stuck, so mostly the Idle), blended in over
  0.2 s (`LOCOMOTION_FADE`): its first pose near the Idle's, as the Spawn's last is (Animations.md 58, round 2).
- **Only the nearest bodies play it** (the animated set); the rest of a big crowd sinks straight down. So most of
  the going under a player sees at the back of a crowd is the plain sink, and the clip is for the ones that go under
  near them (a small crowd, a teammate's crowd next to them).
- **Its personality is its Spawn's, the other way**: each type gets itself in as it gets itself out (Animations.md
  58's table), never the Spawn played backwards (the root held, the snaps and the "spat out" read return). Ideas, one
  each:

  | Set | Going under |
  | --- | --- |
  | `Mummy` | sinks as into quicksand, the good left hand clawing at the floor to the last, the dead right arm gone first |
  | `MummyEmbalmer` | dives in head first with both hands, scrabbling down as if digging, the feet kicking last |
  | `MummyCat` | digs as a cat does, front paws throwing sand back between its legs, and slips into the hole |
  | `MummyCroc` | rolls in sideways as a crocodile into water, the tail sweeping, the snout last |
  | `MummyUshabti` | screws itself down rocking edge to edge of its base, a step lower each rock |
  | `MummyGuard` | lays its lid flat over itself and sinks under it, the lid going down last (it rides its own bone) |
  | `MummyPriest` | plants its staff and slides down it as a pole, the crystal going under last |
  | `MummyColossus` | sinks slowly and heavily, each lurch stopping hard, the stone grinding, the head last |

  The Falcon (it flies) and the Fossil Guard (the boss's, never a wave body) never go under.
- **Its beats**: the sand each hand, foot, lid or staff throws up as it breaks the floor going down, as the Spawn's
  `riseBeats` (a `burrowBeats` table from the clip's `beats`, thrown by a `mummyFx.BurrowBeats` beside `RiseBeats`;
  today one heave of sand at its feet as it starts).
- **Its sound**: one going-under cue a type, in its family (Sounds.md); none today.
- **Before showing**: the Spawns' checks (`mummy_clips.py measure`, `snaps.py`, filmed over a solid floor as
  `rise_film.py` does, the root still), and in a playtest a body going under near the camera.

## 7. Open

- **Does a map spawn only its boss's family, or zombies mixed with it** (for example zombies with scarecrows coming in
  more and more as the Gardener nears)? The Spider Queen is the second boss on both Pirate Cove and Grass Lands
  (PlanBosses.md), so the Infested would appear on both. This decides how many types each family needs.
- **Forms in the Index** (proposed, not decided): no entry of their own; once a player has met a type's heavy, that
  type's picture shows it standing beside the normal one at its true size, and the details read its numbers against
  the type's; the other forms met are listed on the type's entry. How often a body comes with a form is balanced
  later (the user). A heavy 1.5x big seen 1.5x farther off is the size of a near Basic on screen: its slow walk is the
  second tell, so check it in a crowd before a first showing.
- **Armoured against Heavy**: as the user put it ("really tanky and slow"), Armoured is the Heavy without the size and
  the extra damage. Keep both, or give Armoured something of its own (a front that takes little damage is the Guard's)?
- **What the forms cost in models**: a family's 11 models (the Basic's five looks, the Fast, the AoE, the Exploding,
  three uniques) take about 10 heavies and 11 each of Armoured, Volatile and Banner Bearer as meshes of their own, and
  Toxic and Fire as textures on the shared meshes: about 75 meshes or textures a family. Only the family in play is
  fetched (`warmAssets`), but each is an upload and a Blockbench check; a form could come on fewer looks of the Basic.
- **The Stone Colossus against the Heavy form** (settled in part, 2026-12-13: it is a miniboss at 2x, bigger than any
  heavy; 2026-12-14: its stamp's shockwave is what it does apart from a heavy, 2.5x and no forms proposed in section
  4's "Sizes"; a slow upright walk of its own is open).
- **The mummies' rework, in order** (2026-12-14, section 4): the Falcon flying (the most code: height on the server's
  hash and the client's drawing, the dive's clock, four clips), the Guard's charge, the Priest's stand-off and cast,
  the Embalmer, the Colossus's stamp; the sizes and the Fossil Guard's model once the user picks them.
- **The crocodile brute's green against the zombies' grey-green**: it matters only if a map mixes the two families (the
  first point here); check them side by side before a first showing.
- **The names of the mummies' non-mummy types** (the cat, the crocodile, the statue): plain words a kid reads at a
  glance, still to pick ("Fire Statue" was offered for the Exploding).
- The order of work: the zombie's looks into the game and the Index arrows first (the designs exist), then the
  mummies, then the Gardener's rework and the scarecrows, then the Infested.
