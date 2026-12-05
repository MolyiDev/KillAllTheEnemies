# Classes and abilities (plan)

Each class has **2 abilities and 1 ultimate**. **Human is built** (2026-11-21, unplayed) and is every player's
class: `Data/Classes/Human.luau` listing `Data/Abilities/`, each ability's code in `AbilityService/Kinds/` and
`AbilityController/Kinds/`; Q Decoy ($40 a use), E Foam Cannon ($50), G Orbital Cannon
(free, filled by kills; the console's `ult` fills it). The defenses are hidden from the HUD and their keys unbound.
**The Minotaur is built too** (2026-12-04, seen in ror only, unplayed: its section below has what was built and what
is not checked). **The Lich is built** (2026-12-05, seen in ror only, unplayed, its models and clips uploaded: its
section below). The other classes are design only.

## The old Game place

9 classes (Survivor, Scout, Demolitionist, Engineer, Reaper, Outbreak, Warden, Stormcaller, Phantom), each with 3
abilities (Q / E / F) and a passive, no ultimates (`research/Review-Combat.md` 1.2). The starting class is
**Survivor** (Common, price 0, `ClassesConfig.Default`): Adrenaline (move and reload speed), Quick Heal, Last Stand
(damage resistance below 30% health) and Scavenger (passive, never implemented).

Not kept: all three are self-buffs where a number goes up and nothing happens on screen. **Human** replaces it as the
starting class.

Old classes whose work can be reused: Outbreak -> Zombie, Phantom -> Ghost, Reaper -> Vampire (Soul Harvest already
heals on kills).

## The fantasy

Monsters hunting monsters: everybody starts Human, and unlocking a class reads as getting bitten or turned.

- **Players must never look like enemies.** In a crowd of 255 a teammate who reads as a zombie gets lost, and players
  keep their own avatar. The class shows as light touches (a vampire cape, a ghostly trail, a zombie tint on the
  clothes); a full body change happens only during an ultimate, which is also the moment people film.
- **Each class needs enemies of its family in the waves.** The roster today (Basic, Fast, Heavy, Exploding, Slammer,
  ZombieKing) is not themed yet.

## The rule for every kit

- **The ultimate arrives with a big moment, pays off right away, and doubles one of the class's abilities while it
  lasts** (the model: a medic whose Rescue van heals everyone to full, crashes through enemies and doubles Adrenaline).
- Each class leans one way: it kills crowds, or it carries the team.
- No grenade or turret abilities: turrets are already DefenseService's, and a grenade is planned as an upgrade card.
- An ultimate's meter fills from kills, not a timer.
- **A class above Rare (Epic, Legendary, Mythic) also has a passive** (the user's, 2026-12-04), one that shows on
  screen every time it acts, never only a number going up. The Minotaur is Legendary and the Lich Mythic (the
  user's, 2026-12-05: the Lich's passive helps the whole team, it is the stronger against bosses, and its fantasy and
  effects are bigger); whether the Zombie, Ghost, Vampire and Werewolf get one follows the rarity they end up at.

## Human (crowd killer, plus one utility)

Humans are the only class with no powers, so their power is gadgets.

- **Q: Decoy.** Throw an inflatable doll of your own avatar that squeaks. Every monster in range swarms it until it
  pops. Pulls a crowd into one clump, or off a downed teammate. The old Scout's Flare already lured enemies through
  the flowfield, and NavService has a field for targets that are not players.
- **E: Foam Cannon.** Spray industrial expanding foam over a cone. It hardens around monsters and sets them in place
  as stiff blocks for a few seconds. Set foam is brittle: they take extra damage, and a stuck monster that dies
  cracks apart into foam bricks. Alternative: **Net Launcher**, a weighted net that drops over a crowd and ties it up.
- **Ult: Orbital Cannon.** A sky strike on a fixed spot would be Survive a Million Monkeys' Airstrike; this one
  **hunts**:
  1. **Target:** hold up a remote; a thin red pixel dot tracks the ground and a faint guide beam drops from the sky
     for about a second.
  2. **Fire:** a fat white-core beam slams down: flash, a square shockwave ring, heavy screen shake.
  3. **Hunt:** for about 6 s, it goes after the nearest boss in reach, else the thickest crowd, on its own at a capped
     speed, while the caster keeps shooting. Damage per tick
     above 4x a normal enemy's health, so they hit the overkill burst and blow apart into bricks instead of
     ragdolling.
  4. **End:** the beam thins to a line and fades, leaving glowing embers on the ground.

  The beam reaches the sky, so every player sees it from anywhere on the map. One `DamageMultiple` per tick from a
  spatial-hash query; a sweep through 255 bodies is mostly a brick-and-corpse budget question.

Combo: Decoy clumps the crowd, Foam Cannon locks it, Orbital Cannon deletes it.

## Zombie (crowd killer through chain reactions)

- **Q: Spit.** Lob a glob of green goo. Monsters it hits are infected: damage over time, and when they die they pop
  and infect the monsters around them.
- **E: Pounce.** Leap onto a spot and slam it. Each monster bitten on landing heals you. Same leap and slam as the
  Minotaur's Frenzy opens with: change it when the Zombie is designed.
- **Ult: Outbreak.** A scream, the ground cracks green, and every monster in a wide radius is infected and turns on
  its own kind for 8 s. When it ends, every turned monster bursts at once and each burst infects the ones nearby: one
  cast can chain through half a wave. **Spit has no cooldown** during it.

## Vampire (crowd killer who keeps the team alive)

- **Q: Bat Swarm.** Burst into bats and fly through the crowd in a line, biting everything on the way.
- **E: Blood Drain.** Red tethers latch onto up to 5 nearby monsters and drain them. The health is shared with nearby
  teammates.
- **Ult: Blood Rain.** The sky turns red and it rains over the whole map. Every monster bleeds, and every hit on a
  bleeding monster heals whoever landed it. When the rain stops, **every monster below 30% health bursts at once**.
  **Bat Swarm has no cooldown** during it.

## Ghost (utility: saves the team, then punishes)

- **Q: Phase.** Go untouchable and drift through monsters. Anything you pass through is chilled and slowed.
- **E: Haunt.** A scream: monsters in range flee from the players in terror for a few seconds. The panic button.
- **Ult: Witching Hour.** The lights drop and a bell tolls. **Every downed teammate gets up**, and the whole team
  turns into ghosts for 8 s: nobody can be hurt, everyone walks through monsters, and every monster a ghost passes
  through takes heavy damage. **Haunt reaches the whole map** during it.

## Werewolf (pure brawler)

- **Q: Lunge.** A leaping claw strike that tears through a line of monsters.
- **E: Howl.** Damage and speed for you and every teammate in earshot.
- **Ult: Full Moon.** The moon rises and you change into a huge wolf for 10 s (the full body change only ultimates
  get). Every claw swipe mows an arc out of the crowd, **each kill resets Lunge**, and **Howl's buff is doubled**.
  It reads like the Minotaur's Frenzy (huge for 10 s, brawling): the Werewolf is not built and gets another ultimate
  (the user's, 2026-12-04).

## Minotaur (carries the team by moving the crowd; the Minotaur bundle's)

Designed 2026-12-04. The bundle's Double Axe is optional, so the kit never needs it: the horns and a ghost axe do the
work. **Every player of the class wears bull horns**, which the charge and the shove come from. They have one place
on the head whatever else is worn there (the Knight Helmet, the Rex Skull's hood, the Queen's Fangs) and overlap it
(the user's, 2026-12-04: a place fitted to each head piece was too much work to keep up), and grow with the body in
Frenzy. **Every player of the class wears a bull's tail too** (the user's, 2026-12-04): out of the small of the back,
a tuft at its end, in one place whatever else is worn, jointed to move (Models.md section 43; modelled, not in the
game).

- **Passive: Horns.** Monsters you walk into are shouldered out of the way, so the Minotaur never gets boxed in. A
  shove, no damage. In Frenzy the huge shoulders scatter far more.
- **Q: Bull Rush.** Head down, charge forward for about 2 s, steering: the body faces where it runs, never the
  crosshair. Monsters in front pile up on the horns and are shoved ahead in a growing heap, never passed through (the
  Werewolf's Lunge and the Vampire's Bat Swarm cut a line; this one carries it). The charge brakes into its end
  (never a dead stop), the heap is dumped in a tight clump in front of you, each body hurt more the bigger the heap
  was, and the Minotaur roars: a shockwave round it. Run into a wall and the heap is crushed against it in a bigger
  shockwave (the user's, 2026-12-05, after Ballarc's Greatshield charge).
- **E: Ghost Axe.** A huge ghostly double axe rises over you and grows **in three jumps** over 1.5 s (the user's,
  2026-12-05: never smoothly), a rectangle on the floor ahead jumping with it to show where it lands. Press E again to
  bring it down sooner and smaller, or it slams by itself a beat after its last jump: everything in the rectangle is
  crushed and thrown up. It grows on its own, never while a key is held. The rectangle lies along your facing, where
  Bull Rush dumps its clump.
- **Ult: Frenzy.**
  1. **Leap:** a huge leap, steered in the air.
  2. **Grow:** the player grows as they fly, gun and gear with them, and lands at full size, about twice their own.
  3. **Land:** a big crater (the bosses' broken floor): heavy damage, the bodies round it thrown out.
  4. **Frenzy:** for about 10 s, more health, less damage taken, more dealt, and both abilities free on short
     cooldowns. Being huge widens Bull Rush's heap, and **the Ghost Axe grows twice as big, twice as fast**. **The
     weapon in a giant's hands reaches twice as far** (the user's, 2026-12-05: the Spatula's swing longer, the
     Fireball's blast wider): the frenzy only adds to the player's Damage and Area passives, which every weapon
     already grows by. When it ends the extra health goes, never taking the player below 1.

Combo: Bull Rush packs the crowd into a clump, the Ghost Axe crushes it, and Frenzy's leap lands on the next one.

**As built** (2026-12-04; numbers in `Shared/Core/BullRushCore`, `GhostAxeCore`, `FrenzyCore` and `Data/Abilities`):

- **The class's body is 1.12 times an avatar's** (`TClass.BodySize`: the user's, "a little bit bigger by default"),
  sized on the server (`GlobalServer/Utils/bodySize`, from EquipmentService, which already tells every client the
  class). What a client hangs on a body follows its root's size: the pose's joints and a gun's hold
  (BodyPoseController), the worn pieces and marks (EquipmentWearController puts them on again at the size), the
  Double Axe's arms (AxeController), the camera's height (the Frenzy kind), and since 2026-12-05 the other nine
  special weapons' arms, tools and moving pieces (Spatula, Whip, Staff, Flask, Fireball, Dice Cup, Eye Book, Guitar,
  Boombox, through `GlobalClient/Utils/bodyFit`: Animations.md 34). First person's copy of a tool is drawn at the
  tool's own size whatever body holds it.
- **Horns**: every tenth of a second a holder moving 6 studs a second or more shoves aside what is within 2.4 studs
  ahead of them (5 studs to the side and a little on; not again for 0.6 s), a bar of light and dust at the shoulder.
- **Bull Rush**: 40 studs a second for 2 s where the camera looks, turning 110 degrees a second (the caster's client
  runs the body; the server follows the root). It sets off at 55% of that, is at full speed 0.22 s in and brakes over
  its last 0.5 s down to 28% (`BullRushCore.Pace`, both sides), the hooves throwing the floor on ahead. **The body
  faces its run on every client** (`Steer.Face`, which CameraController turns the root to instead of the aim, and
  `BodyPoseController.Ahead` for the torso, the head and the gun), held there through the roar and eased back onto
  the aim after. A heap of at most 36, 8 studs wide, rides rows ahead of the horns; each body taken costs it a fifth
  of the damage, and the dump deals up to 2.5 times it (from 20 caught), then slows the survivors for 1.2 s. **Run
  out, the charger roars** as the heap lands: everything else within 11 studs of them takes half the damage, hops and
  is shoved 5 studs out. **Stopped by a wall or a boss, it slams**: the heap is crushed where it rides 0.1 s later,
  and it and everything within 13 studs of the horns takes the dump's blow 1.4 times over, thrown back off the wall.
  A wall is a charge slowed to a third of its speed with something upright close ahead of the chest (the field's
  sight ray), found the tick it slows, never while it brakes; with nothing found it still ends after 0.18 s stalled.
- **Ghost Axe**: the ghost of the Double Axe's own model stands in front of the caster as long as its rectangle (24
  by 12 at full size, from 30% of that) and **falls flat onto it**, so what it covers is what it crushes. It grows in
  three jumps, 0.5 s apart (`GhostAxeCore.Jumps`: 30%, 53%, 77%, all of it; the blow 40%, 60%, 80%, all of it):
  before each it gathers (a little smaller, brighter), then pops past its new size and back, white-hot, rocked back
  and hopped, its embers thrown off, its caster leaning further back under it. A second press brings it down along
  the aim at the size it has jumped to; 0.24 s after the last jump the caster's client presses for them. Survivors
  are thrown up.
- **Frenzy**: a 0.9 s leap up to 40 studs (the landing steered 16 studs a second with the keys), the body growing to
  twice its size in the air; the landing deals 400 within 16 studs and throws the rest out. For 10 s: half more max
  health, blows taken at 60%, both abilities free every 3 s, Bull Rush's heap and the Ghost Axe twice
  as big (the axe twice as fast), and **+50% Damage and +100% Area on the player's passives** (`TAbility.BonusDamage`,
  `BonusArea`, held in `AbilityService/Empower` and added by whatever sums passives in the place: the match's
  `Utils/passives`, the range's shots). So every weapon's reach, blast, chain and puddle doubles through
  `PassivesCore.Shape` as it would from a worn piece, and every client shapes the giant's weapons the same
  (`wornEquipment.SetBoosts`, told the Area by `FrenzyLanded`). The leaping body faces its flight, as the charge does.
  Then the body shrinks back in 0.7 s.
- **Sounds shipped** (2026-12-05, four rounds, `Assets/sounds/Review/Minotaur/`): fifteen cues under
  `Sounds.Abilities` (BullRushCharge, BullRushBrake, BullRushGore, BullRushRoar, BullRushDump, BullRushCrash,
  GhostAxeRise, GhostAxeGrow1-3 (a bag a jump), GhostAxeFall, GhostAxeSlam, FrenzyLeap, FrenzyLand, FrenzyStep,
  FrenzyEnd, HornsShove), uploaded and in `tools/sounds/Sounds.txt`; ten of them measured in a Lobby playtest (the
  review's README).
- **Not built**: the abilities' card models (their icons are drawn), and a picker for the class in the lobby (the
  console's `class pick minotaur` is the way in).

## Lich (crowd killer through the dead; the Lich bundle's)

Designed 2026-12-04. The Eye Book already gathers bodies and the Phylactery collects souls, so the Lich's thing is the
corpses. **Every player of the class wears an aura**: a faint glow and slow wisps round the body, particles and light
(never a Highlight), thinned by the graphics tier like every effect. Its colour is the Lich's own, shared by Doom,
Grasp and Doomsday, and is neither the Zombie's green nor the Ghost's trail (a cold violet recommended; mock-ups on a
player before the pick).

- **Passive: Doom.** A skull always hangs over the toughest monster near the Lich, and it takes more from everybody
  (the Curse debuff). When it dies the skull moves to the next toughest.
- **Q: Corpse Lance.** Every body that died near you in the last few seconds bursts into a spike of bone that flies at
  the Doomed monster first, then the nearest living one. Nothing in an empty field, a lot after a big fight.
- **E: Grasp of the Grave.** One giant skeletal hand, a single hit with no grip (the user's, 2026-12-04, from a
  showreel's 0:14 to 0:19, `https://www.youtube.com/watch?v=TMajNO4CqG0`):
  1. **Burst:** it claws out of the floor just in front of the Lich.
  2. **Travel:** upright, claws up, it slides forward a little above the floor, its base breaking the floor as it
     goes (`brokenFloor`'s slabs along its path), then steers into the nearest boss in reach, else the thickest crowd,
     as the Orbital Cannon picks, turning at a capped speed so it reads.
  3. **Slam:** it topples palm first onto its target: one `DamageMultiple` on the palm's footprint, a flash in the
     Lich's colour. The palm lands an arm's length ahead of the base, so it steers to put the palm on the target.
  4. **Pulled under:** what the slam kills sinks into the floor instead of ragdolling and leaves a pile of bones that
     counts as two corpses for Corpse Lance.
  5. **Sink:** the hand sinks back into the floor where it fell.

  Not the Ghost Axe: the axe comes down from above on a rectangle along your facing; the hand comes up from the
  floor and picks its own target.
- **Ult: Doomsday.**
  1. **Sky:** storm clouds roll over.
  2. **Guards:** two giant skeletons claw out of the floor, one on each side (four was too many, and the one in front
     stood in the ray: the user's, 2026-12-05), and keep those posts as the Lich walks.
  3. **Ray:** the Lich raises the book and fires a wide ray straight ahead: everything it crosses is hurt and
     **Doomed**, a line of them instead of one.
  4. **Guard:** the sky clears, and the skeletons guard for about 10 s, each striking the monsters coming at the Lich
     from its side with a swing left, a swing right or a slam on the floor, Doomed ones first. **Corpse Lance has no
     cooldown** meanwhile.
  5. **End:** they collapse into piles of bones, each pile corpses for Corpse Lance.

Combo: Doom marks the big one, Grasp kills a crowd and leaves bones, Corpse Lance turns them into spikes that hunt
the Doomed one, and Doomsday dooms a whole line, guards the Lich and leaves its skeletons' bones for one last volley.

**As built** (2026-12-05; numbers in `Shared/Core/LichCore` and `Data/Abilities`; drawn by `Client/Utils/lichFx` and
`doomFx`, `corpseLanceFx`, `graspFx`, `doomsdayFx`, `doomRayFx`, `bonePileFx` over it; VFX.md 67):

- **The aura and Doom.** Every player whose class has the passive wears an aura (`doomFx.Aura`; who is a Lich is
  `EquipmentWearController.ClassOf`): violet tongues of soul fire and wisps lifting off the body over a dark smoke of
  the hue, locked to the body (it goes with it, never trailing) and drawn behind it, fire off both hands, a low dark
  mist at the feet, and a violet light breathing on the torso: about sixty particles alive. The first build's faint
  wisps were "too little of an effect"; the circle under the feet of the second was taken off (the user's,
  2026-12-05). Every 0.3 s each Lich's mark looks
  among the bodies within 45 studs: a boss before anything, else the most max health, the nearer of equals. It stays
  on its body until that one dies, is 1.3 times the reach away or another is 1.25 times as tough. The marked body
  holds a curse of 6 stacks (30% more from every blow; a boss 3, 15%) through `DebuffsService.HoldCurse` (set, never
  added, so the look does not stack it), which also tints it the debuffs' violet. The skull is 62% of its body's
  height (0.36 to 1.5 of the model), faces whoever looks at it, bobs, chatters its jaw every few seconds, and flies to
  the next body in 0.42 s on an arc, snapping its jaw as it arrives. **The marked body dies into a pile of bones**
  where it fell, two if a Grasp of the Grave killed it (struck by its palm or forearm in the last 0.6 s; the palm lays
  no pile of its own for it) (the user's, 2026-12-05): the Doom passive lays them (`Doomed.IsMarked`,
  `Corpses.WasGrasped`).
- **Corpse Lance** (Q, $40, 8 s): fires from the piles of bones within 25 studs of the caster (`AbilityService/
  Corpses`: a Grasp's pile is 2 spikes, a guard's 6), up to 24, the nearest first. **A cast is five spikes or
  more**: what the piles do not give comes out of the floor 4.5 studs from the Lich's own feet, fanned 42 degrees
  apart about the way they face. Where a body merely died no longer counts (the user's, 2026-12-05: those bodies
  "didn't leave any piles of bones so there is no point on making them raise from there"); the first build counted
  every death within 6 s, and refused the press with nothing lying near. Each spike flies at a Doomed body the spikes
  before it will not have killed, else the nearest living one to where it burst out (50 studs round the caster), and
  is dealt as it lands (50 a spike): the floor cracks open in a crater where it comes up and it is driven up out of it
  to hang 5.5 studs over the floor (over the crowd's heads), 0.42 s before the first flies; then 0.045 s apart each
  climbs and dives on a curve through its body into the floor at its feet, the flat way and 12 studs at 120 studs a
  second (0.3 to 0.85 s), a crater where it goes in. It quivers, stands 1.1 s and sinks back into the floor over 0.5
  s shedding bone. A spike whose body is gone takes the nearest within 9 studs. Five looks, dealt by where a spike
  bursts out.
- **Grasp of the Grave** (E, $50, 12 s): the hand claws out 5 studs ahead over 0.55 s and slides, from 35% of 30
  studs a second up to all of it over 0.4 s, for 3 s at the most, **steering as it goes and never standing to turn**
  (the user's, 2026-12-05: it "should not change rotations on the attack, it should change its rotation while
  moving"). It goes for the nearest boss within 60 studs of its caster it can reach, else the crowd worth most: up to
  six crowds weighed a look (every 0.15 s) by the bodies its palm would hit, less 35% for each second it would take
  to be over them, worked out by sliding there in steps (`LichCore.GraspReach`). Its steering is `LichCore.GraspSteer`,
  shared with the film: with the crowd ahead and past its palm's reach it takes the circle whose palm passes over it
  (the hole and the palm go round one middle), with it behind or inside its reach it veers off at its full 250 degrees
  a second until it has room, then comes round. Every spot from 60 studs ahead to 20 behind and 40 to each side is
  reached (checked in lune), 1.2 s on the mean and 2.4 at the worst. **The slam is one motion with the slide** (the
  user's, after a reference video: "the arm goes out moves and lands smoothly, it already starts falling while moving
  so it never stops"): once its palm, with what it will slide on as it falls, lines up with the crowd (within 1.5
  studs of its middle, or 3.5 as it starts to pass it by), it topples over 0.6 s while sliding on at its speed, slowing
  to a quarter only over the last 40% (`LichCore.GraspSlid`), its way held: the palm lands about 29 studs ahead of
  where it started down. Its first build stood still, the second whipped round on the spot, the third raced and
  stopped and rocked back before falling. **It hurts what it ploughs through** (the user's: "the arm does not damage
  while moving"): every body within 3.4 studs of its hole takes 30% of its damage once, and is shoved 8 studs off its
  way to the side it stood on (and thrown that way on each client if it dies: `blasts`). The furrow: every 2.4 studs
  dust, a glowing square, a chunk of floor stood up either side (half the time a second further out) and bricks
  thrown off both sides and ahead. **No warning on the floor** (the user's: telegraphs only for "things that the
  player can be 'where this will land?'").
  The palm's blow: 160 on everything within 7 studs of the palm's middle (1.5 past it), the
  survivors thrown up. What it kills is pulled under on each client (`Client/Utils/sinks`, a corpse that goes down
  as it stood) and the first 8 leave a pile of bones for 14 s. The hand is the model at Radius / 7 (level 6: 9.5).
  Its Smash pose as modelled leaves the palm 6.5 studs up: the code tips the forearm 26 degrees further.
- **Doomsday** (G, 100 kills): two guards at the model's own size (23.8 studs) claw out 18 studs left and right of
  where their Lich faced as they cast (four, one ahead in the ray's way, were "too much", the user's, 2026-12-05), from
  0.5 s, 0.16 s apart, and **stay where they rise until they are up**; then they **hunt on their own** (the user's:
  they "slide when the player moves even when they are already coming out of the floor ... should move freely and go
  towards the enemies to kill them by themselves"), each **from 1.5 s into its own rise** (past its roar: "they go out
  of the floor and stay still for some seconds", round 6, when both waited until 3.1 s): every 0.25 s each picks the
  thickest crowd within 60 studs of its Lich (a Doomed body counting for three, a stud further off a twenty-fifth of a
  body less, the one it already hunts 1.25 times), **minding the other guards** ("so they don't go for the same target
  if not needed and they don't end up inside each other"): a crowd within 20 studs of what another guard hunts or of
  where it floats counts a fifth, one nearer another guard 0.6, one the ray burns a fifth. It floats there gathering
  speed and braking (26 and 34 studs a second a second, at most 20) turning at most 160 degrees a second, never within
  17 studs of another guard (any Lich's) nor, while the ray burns, within 8 studs of its sides, and strikes the crowd
  once within 14 studs, glided up to 6 more to put the blow on it (never nearer another guard): a swing left, a swing
  right, a slam in turn. With nothing to hunt it goes back beside its Lich, and never further than 75 studs from them.
  A swing deals 140 on a band 16 by 6.8 studs 10.4 ahead and rakes the survivors 7 studs aside; a slam 224 round each
  fist (4.8 studs, 5.2 either side, 11 ahead) and throws them up. Where they are is told ten times a second
  (`DoomsdayGuardsMoved`), and every client carries them on between words. At most 4 guards stand in the place. **The
  ultimate's bar holds full until the first one hunts** (`GUARD_AT`, 2.0 s in) and burns down over their 10 s.
  The ray charges from the cast in a ball before the Lich (4.5 studs ahead, 4 up) and is fired 2.5 s in along the
  caster's aim (0.35 s later the server fires it the way the body faces): level, 14 studs wide (10 before the user's
  "it should be bigger"), out to the first wall or 300 studs, and it **burns 3.2 s and is steered** (the user's: "just
  like the one of Vel'Koz ... bend a little while it is steering"): the caster's client tells its aim every 0.08 s
  (its own press, `Wants`), the near part turns onto it **as a heavy thing** (`LichCore.RaySteer`: "smoothly and
  slowly, not instantly ... changing directions instantly makes it look robotic", round 6): its turning speed eases
  toward what the aim asks and the aim asks less as it closes, at most 40 degrees a second, so a sweep gathers speed,
  slows onto the aim and never swings past it; the far part, from 35% of its length, follows the near one's way at 3
  of the way a second (`LichCore.RayPoint`: one curve through the two legs' corner), so a sweep bends it. **On a wall
  it burns as the Laser Cannon's beam does** (round 6): it lands as a blast on its first touch and on each wall it is
  swept onto, lights the wall, tears it up and writes a scorch along it. It follows its Lich's feet. 300 to everything it crosses (a body once) until its last
  0.32 s, tested against its bent line in ten pieces, and everything it leaves alive is Doomed until the guards fall
  (a curse of 6). Where it runs is told 15 times a second (`DoomsdayRaySteered`); the caster's own screen steers it
  at once. At the end the guards die one after another, 0.2 s apart (`LichCore.GuardEnd`: the Death, 6.4 s, coming
  apart as it goes down, the left guard on its left and the right on its right; its clips and the Hits uploaded
  2026-12-05, Animations.md 38), each into a pile worth 6 spikes for 16 s where its ribs land. A guard cannot be
  hurt, but flinches when an enemy's or a boss's warned blow lands on it (`doomsdayFx.Struck`, the Hit clips).
  **Corpse Lance alone** is free and back every 0.6 s meanwhile (`TEmpower.Kinds`).
- **No blow of the Lich's is warned of on the floor** (the user's, 2026-12-05): the palm, the guards' blows and the ray
  find their own targets in plain sight; a warning is for a blow whose landing its player must judge (the Ghost Axe,
  Frenzy). The first build drew the palm's circle and the guards' bands and fists as enemies' warnings; the ray's
  charge is its warning.
- **The guards rise to the sides**, out of the ray's way and its Lich's view ahead, and are drawn solid to everyone
  (the caster's own were 30% see-through to them, 72% near their eye: "looks bad", the user's, 2026-12-05).
- **Not built**: sounds (every cue is named under `Sounds.Abilities` and silent until its listening round: LanceCall,
  LanceBurst, LanceFly, LanceHit, LanceStick, GraspCall, GraspBurst, GraspTear, GraspFall, GraspSlam, GraspPull,
  DoomsdayCall, DoomsdaySky, DoomsdayCharge, GuardRise, DoomsdayRay, DoomsdayRayBurn, DoomsdayRayOut, GuardSwing,
  GuardSlamUp, GuardRake, GuardSlam, GuardFall, DoomLand, DoomPop), the abilities' card models, a picker for the class in the lobby (the console's `class pick lich`), a
  dummy pulled under in the range (it falls as any), and the numbers' balance (none of it went through
  `tools/lune/run.luau`).
- **Uploaded 2026-12-05** (the user's word), by group 34796361: the hand, the spikes, the piles and the skull (4
  Models holding 55 meshes, and the Bone and DoomSkull maps: `Assets/models/Abilities/Lich/asset_ids.json`), the giant
  skeleton's rig and its eleven clips (`GiantSkeleton/fbx/ids.json`, the Death and Hits the same day; the clips' ids are `LichCore.GUARD_CLIPS`). All of
  it is `Assets/models/Abilities/lich_models.rbxm`, mapped by Rojo to `ReplicatedStorage.Models.Lich` in both places.
  **Still to do in Studio**: paste `Assets/effects/lich/lich_effects.luau` into both places and save (until then the
  models are drawn and every burst is skipped), and count blank MeshParts in a first playtest.

## What it costs to build

- **How a class is added** (2026-11-30): each ability is a data file in `Data/Abilities/` (an `EAbilitiesIds` id, a
  `Kind`, its numbers and level steps), and a class is a file in `Data/Classes/` listing two of them and an ultimate.
  An ability that behaves like one already built is only a data file; a new behaviour is a new `TAbilityKind`, a
  module in `AbilityService/Kinds/` (the rules) and one in `AbilityController/Kinds/` (what every client sees), and
  its line in both `KINDS` tables. Nothing in a kind knows its class, so two classes can share one, and a mode that
  deals abilities at random only builds a different loadout.
- **What the Minotaur added to the contracts** (2026-12-04): a kind may take the slot's press while its last cast
  is out (`Recast`, the Ghost Axe brought down) and ask for that press itself (`Wants` on the client); a class
  passive that does something is a kind of its own (`TClassPassive.Kind`, `AbilityService/Passives`,
  `AbilityController/Passives`); an ultimate that boosts the other abilities writes a leaf they and the service read
  (`AbilityService/Empower`: size, free, a short cooldown), so no kind knows another; and a kind that runs the local
  body writes `AbilityController/Steer` (where it walks and how fast: TimeController is still the one writer of the
  walk speed). The server carries bodies with `EnemyMovementService.Carry` and throws them up with `Toss`.
- **Still to do for a random-ability mode**: `Abilities.State` names the class, not the abilities in each slot, and
  ability levels are saved by class and ability name (`AbilitiesCore.LevelKey`), which assumes one class an ability.

- **Haunt** is cheap: the monsters walk up their flowfield instead of down it.
- **Outbreak** needs monsters that can fight monsters: new targeting work.
- **Full Moon** needs a wolf body swapped in for the ult.
- **Frenzy** scales the avatar on every client (`GlobalClient/Utils/bodyScale`: a local `Model:ScaleTo` about the
  root, the caster's own client included), never on the server. Built first as steps of `ScaleTo` on the server
  through the leap, the body never left the floor: each step wrote every part's place from the server's copy, a few
  frames old, and the client took it for a move (found by another session in the range, 2026-12-05; scaling about
  the root there changed nothing). The server scales a body only as it loads or changes class. Played in the range
  after: the leap carried the body 20 studs across and 14.7 up while it grew from 1.12 to 2.24, its gun and the
  camera's height with it, and it was back at 1.12 with its walk, jump, horns and tail as before once it ended. A
  client that comes in mid-frenzy sees that body at its own size until the frenzy is over.
- **Doomsday's skeleton is modelled and rigged** (2026-12-04 and 05, not uploaded, not in the game;
  `Assets/models/Abilities/GiantSkeleton/`, Models.md section 42, Animations.md section 35). Its blows are made and
  the user accepted them (films in `preview/clips/`): the guard's Idle (3.6 s loop), **SwingLeft / SwingRight** (2.0 s,
  the blow at 0.9: an overhand claw, the hand taken up and back past the head, then down across the front, on the
  floor 11 to 13 studs ahead and raking from 8 studs on its own side to 8 on the other) and the **Slam** (2.55 s, the
  blow at 1.17: both hands shut into fists on the way up, a hammer blow on the bottom of each fist, the two 5.2 studs
  either side of the middle and 11 ahead). Each has a `Chain` beat from which the next may start. **The Rise (1.9 s)
  and the Collapse (1.8 s) are made** (2026-12-05, not judged by the user: Animations.md 37). It FLOATS (the user's: easier to animate): a
  torso with no legs, its spine a tail of loose vertebrae, huge clawed hands on floating forearms, so "claw out of
  the floor" is a rise to its ribs. The bosses' bone with the Phylactery's soul blue and iron; the user picked its
  head (the Mask) and its teeth (the Fangs) from variants. 23.8 studs tall as drawn: its size in a match is still
  to pick, as is what the camera does with the one standing behind the Lich. Every piece is rigid on one of 55
  bones, so the end (a pile of bones) is each piece falling by itself.
- **Grasp of the Grave's hand is modelled** (2026-12-04, source files and previews only: no rig, no clips, not
  uploaded; `Assets/models/Abilities/SkeletonHand/`, Models.md section 44). A forearm and hand, right and left, in the giant
  skeleton's bone, soul blue and iron: clawed, a soul shard floating over the back of the hand (the palm is bare: it
  comes down palm first on what it hits, the user's), a broken shackle on its forearm. 19.8 studs tall as drawn (its
  forearm lengthened to a real arm's share, 2026-12-04): its size in a match is still to pick. It travels in its Claw
  pose and slams in its Smash pose, both leaning about the elbow, which stays in the floor; the Grab pose goes unused
  now that there is no grip.
- **Corpse Lance's spike is modelled** (2026-12-04, source files and previews only: no rig, not uploaded;
  `Assets/models/Abilities/BoneSpike/`, Models.md section 45). A harpoon of bone in the giant skeleton's bone with
  the soul's marrow burning out of its broken butt, in five looks (Lance, Tusk, Femur, Spine, Fork) so a volley is not
  one spike repeated, each with four loose chips on bones of their own. About 6 studs long as drawn: its size in a
  match, and how a look is dealt to a body, are still to pick.
- **The piles of bones are modelled** (2026-12-04, source files and previews only: not uploaded;
  `Assets/models/Abilities/BonePile/`, Models.md section 46). Five piles (Throne, Cage, Logs, Totem and the small
  Scrap) in the giant skeleton's bone and on its texture: block skulls, thigh bones, a rib cage, and a stretch of
  spine whose soul spikes are the glow a Lich looks for (a pile is a charge for Corpse Lance). Bones only, each
  resting on the floor or on another. 219 to 442 triangles, one mesh's worth each, 2.8 to 4.2 studs across as
  drawn: their size in a match, which pile a death leaves, and how one arrives and is spent, are still to pick.
- **Doom's skull is modelled** (2026-12-04, source files and previews only: not uploaded;
  `Assets/models/Abilities/DoomSkull/`, Models.md section 47). The passive's icon as a model: a skull cut from the
  Lich's violet crystal, a V of brow over slit sockets with an ember in each, two rows of fangs locked like a zip
  (the giant skeleton's teeth), and a chevron under it pointing down. Its jaw, embers and chevron are bones of their own (the jaw snaps, the embers
  flare, the chevron bobs). 4.7 studs wide and 7.6 tall as drawn: its size in a match, how it faces and how it
  moves to the next monster are still to pick.
- **Doomsday's skeletons** are a new giant rig with three blows (`anim/clips.json` has each one's beats, the rake's
  line and where the fists land, in the model's studs: scale them with the size picked). Allies that cannot be hurt, so no Highlight; a match
  with several Liches caps how many are up.
- **Corpse Lance** fires from the server's short list of where bodies died (the last ~8 s): corpses are the clients'
  alone, and the death spot is the one both sides agree on. **Doom's skull** floats over the body, never a Highlight.
- **The marks** (infected, bleeding, foamed) tint each enemy's own Highlight: nothing new may use a Highlight, so the
  255 cap holds.
- **Blood** is red glowing pixels and bricks, not liquid, in keeping with the toy look.
- Every area hit is one `DamageMultiple` per tick, never one call per enemy.
