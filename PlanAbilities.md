# Classes and abilities (plan)

Each class has **2 abilities and 1 ultimate**. **Human is built** (2026-11-21, unplayed) and is every player's
class: `Data/Classes/Human.luau` listing `Data/Abilities/`, each ability's code in `AbilityService/Kinds/` and
`AbilityController/Kinds/`; Q Decoy ($40 a use), E Foam Cannon ($50), G Orbital Cannon
(free, filled by kills; the console's `ult` fills it). The defenses are hidden from the HUD and their keys unbound.
**The Minotaur is built too** (2026-12-04, seen in ror only, unplayed: its section below has what was built and what
is not checked). **The Lich is built** (2026-12-05, seen in ror only, unplayed, its models and clips uploaded: its
section below). **The Witch is built** (2026-12-05, seen in ror, cast in a Lobby playtest by probe, its models uploaded; riding her
broom all the time from the same evening, seen in ror only: its section below). The other classes are design only;
the next two to build are the Mandrake (Rare) and the Gargoyle (Epic), picked 2026-12-06. **The Gargoyle is built**
(2026-12-06: its statue, clips and effects in the game, cast in a Lobby and a Game playtest by probe, its looks not seen
by the user, its sounds silent: its section below). **The Mandrake is built** (2026-12-08: its pod's four levels, seed,
roots and twelve clips uploaded and in the game, its effects in all three places, filmed in ror, cast in an AFK and a Game
playtest by probe, its looks not seen by the user, its sounds silent, its worn spitter shoulders in the game and moving,
not seen by the user: its section).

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
- No grenade abilities: a grenade is planned as an upgrade card. **Turrets are one class's** (the Mandrake's
  Spitter Pod, on DefenseService's turrets: the user's, 2026-12-05), never a HUD button of everybody's.
- **Support classes make the team want them** (the user's, 2026-12-05, after Survive a Million Monkeys' Medic and
  Engineer): what they make is used by the others (the Witch's heals, of players and, from 2026-12-08, of anybody's
  placements: the Mandrake's pods, the Gargoyle's statues), so a player alone with a placing class wishes for a
  Witch to duo with.
- An ultimate's meter fills from kills, not a timer.
- **Aimed at means the body the crosshair is on** (the user's, 2026-12-05, two rounds on Potion Toss): the crosshair's
  ray goes through bodies and lands on the floor or wall behind them, so a kind that picks a body sends the point on
  the body under the crosshair (`WeaponController.AimOnBody` through its `AimAt`), never the first body along the
  head's line (a camera above sees past the one in front).
- **A blow that bursts where it lands goes where it does most** (the user's: "the most smart aim it can be"): through
  `AreaAimCore`, as the bursting guns are, counted where the shot really bursts (a straight one on the first body in
  its way, a gun's lob along its own flight), the body under the crosshair kept in the burst.
  `tools/lune/areaaim.luau` measures a new one before it ships.
- **A heal goes to players first and is never wasted** (the user's): a teammate under the crosshair before any monster,
  a heal with nobody hurt goes at the monsters instead (Midnight Ride's two bottles), and a healing blow can hurt too
  (Potion Toss's splash burns monsters as healing burns the undead).
- **A class above Rare (Epic, Legendary, Mythic) also has a passive** (the user's, 2026-12-04), one that shows on
  screen every time it acts, never only a number going up. The Minotaur is Legendary and the Lich Mythic (the
  user's, 2026-12-05: the Lich's passive helps the whole team, it is the stronger against bosses, and its fantasy and
  effects are bigger). The Witch is Uncommon and the Mandrake Rare, with none; the Gargoyle is Epic, with one
  (the user's, 2026-12-06). Whether the Zombie, Ghost, Vampire and Werewolf get one follows the rarity they end up
  at.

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
  3. **Hunt:** for about 4 s (6 until 2026-12-07, Balance.md section 15), it goes after the nearest boss in reach,
     else the thickest crowd, on its own at a capped speed, while the caster keeps shooting. Damage per tick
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

## Witch (carries the team by healing it)

Designed 2026-12-05, the team's medic (Survive a Million Monkeys' Medic is Medkit, Healing Pod and Code Blue: these
take the job, never the names). **Every player of the class rides her broom all the time** (since 2026-12-09 every
Witch whose bundle gives her Broom Ride, the others walk in the hat the class comes with: PlanCosmetics.md section 8;
the user's, 2026-12-05:
a broom on the back fought the guns carried there, and riding it is the class's look), and a few sparks drift round
the hands; no hat, which would fight the head pieces. The ride is drawn only: her body walks, jumps, climbs stairs
and is hit exactly as any other, so no player stands where enemies cannot reach and no warning misses her for it.

- **Q: Potion Toss.** Lob a bottle on an arc at the teammate under the crosshair, else at the Witch's own feet when she
  looks down at them, else a hurt structure under it, else the monster under it, else the most hurt teammate in reach
  (players first: the user's, 2026-12-05; herself on purpose: 2026-12-08). It smashes in sparkles, **heals every player
  and structure in its splash by how near** (all of it right where it lands, a little at the splash's edge: the
  user's, 2026-12-08), so a bottle on a monster beside her heals her too, and its splash burns the monsters there as
  healing burns the undead (the user's, 2026-12-05); teammates see it coming, which reads as help sent. With nobody
  near it heals the Witch, so a press always acts.
- **E: Cauldron.** Plant a bubbling cauldron. Teammates inside its ring heal over time; monsters that wander in are
  boiled and spat back out. It pulls the team round one spot, and **it has health**: monsters chew it as
  they do any placement.
- **Ult: Midnight Ride.** The broom she rides climbs into the air and flies a wide circle over the team for 8 s, steered. Her first pass
  heals everyone to full at once, and her trail rains healing sparks. **Potion Toss has no cooldown and throws two
  bottles** during it.

**The bottle is modelled** (2026-12-05, source file and previews only: not uploaded, not in the game;
`Assets/models/Abilities/HealingPotion/`, Models.md section 49): a heart of glass full of red potion, a gold ring, twine,
a tag with a heart on it and a cork sealed in red wax, the Poison Flask's sister. What heals carries a heart where the weapons carry the skull (the user's).

**The broom is modelled** (2026-12-05; `Assets/models/Abilities/Broom/`, Models.md section 50, uploaded with the
class's other models below): a crooked branch with a knobbed tip, a glass heart hung under it on a cord (its charm,
the one thing that glows, on a joint of its own), a linen grip, a red collar with a gold heart on each side, and a
plump straw brush with a ragged tail; no saddle (the user's: "a normal broom is better"). 7.5 studs long, drawn at
0.8.

**The cauldron is modelled** (2026-12-05, source file and previews only: not uploaded, not in the game;
`Assets/models/Abilities/Cauldron/`, Models.md section 51): a fat pot of violet cast iron on four long legs over a
campfire (eight fat logs piled in a star on a bed of coals), full of the Healing Potion's red brew, a gold belt round
it with a ruby heart for a buckle front and back (the mark, and what glows), a handle joined to each side (an ear, or
a ring hung in a clasp: the user's two pictures, the ear in the file), bubbles heaped over the rim, the brew run down
it in tongues, a heart of foam on the brew and a wooden ladle whose end is a red heart. Its bubbles, its ladle (which
stirs), its brew and its fire are pieces of their own. Drawn 3.9 studs across the belt and 3.7 to the rim: its size
in a match, how it arrives and what its ring on the floor looks like are still to pick.

**Heals structures too** (the user's, 2026-12-08; built 2026-12-08): both placing classes' structures are alive
(the Mandrake's plants, the Gargoyle's stone creatures), so the Witch is the one who mends them, which makes her the
class every builder wants beside them (the Mandrake's Bloom was given up for it). Structures join the field she
heals through (`TField.Standing`, `HealthOf`, `Heal`; for structures `TField.Defenses`, `HealDefense`, `HealWard`, gathered with the
statues by the leaf `AbilityService/Structures`):

- **Potion Toss** (built): the teammate under the crosshair, then the Witch's own feet, then a hurt structure under it
  (a worn statue, which no ray meets, is found by `statueFx.Hit`; a defense by a ray at `Workspace.Defenses`), then
  the monster under it, then as built. Players first and never wasted still hold: a full structure is passed over as a
  full teammate is, and an empowered throw aimed at a hurt structure is not sent at the monsters (its second bottle
  goes to the most hurt teammate, or with none hurt to the structure again). Every structure in
  the splash is healed by how near its footprint (a statue's plinth) is, all of it on the one smashed on.
- **Cauldron** (built): its ring heals every hurt structure whose footprint (a statue's plinth) is in it, a tick's
  worth each tick, as it heals teammates.
- **Midnight Ride** (built): its first pass heals every structure to full as it reaches it, however far, as it heals
  players; its sparks heal every hurt structure whose footprint is in their reach under her as they heal teammates;
  its bottles are Potion Toss's.
- Barricades count, but nobody places one today. How a hurt structure shows (a bar, a tint) is the game's to show,
  never the model's.

**Not a revive.** Revives are sold (`EProducts.Revive`) and free at a wave's end, and the Ghost's Witching Hour
already gets everybody up: a potion never raises a downed teammate. Not the Vampire either: that one heals by draining
monsters, the Witch heals straight.

**As built** (2026-12-05; numbers in `Shared/Core/WitchCore` and `Data/Abilities`; drawn by `Client/Utils/witchFx` and
`potionFx`, `cauldronFx`, `rideFx` over it; VFX.md 70):

- **Uncommon, no passive, the Starter Pack's class** (the user's, 2026-12-05): the 99 R$ pack gives it with the
  Revolver and 5,000 Gems (`ShopCore`), and its card on the classes screen reads STARTER PACK while locked
  (`TClass.Bundle`). Its emblem is Human's until its icons are drawn; its ability cards are its own models
  (`AbilityPicture`'s `CLASS_MODELS`). The console's `class pick witch` still puts it on for a test.
- **Healing reaches players through the field** (`TField.Standing`, `HealthOf`, `Heal`): the match's CharacterService,
  the range's own health (`RangeTricksService.Heal`). Nothing heals a downed player.
- **Potion Toss** (Q, $35, 6 s), **players first** (the user's, 2026-12-05): the teammate aimed at within 70 studs of
  the Witch (Range), else the monster aimed at (a bottle at a monster heals nobody and splashes on it, wherever it has
  got to). **What is aimed at is the body the crosshair is on**: the client sends the point where the crosshair's
  ray goes into it (`WeaponController.AimOnBody`, the body that turns the crosshair's corners pink, through the
  kind's `AimAt`), and a body that point is on comes first; then the first whose middle the line from her head to the
  aim point passes within 2 studs of (plus its half width); then one within 7 studs (Radius) of the aim point. The
  crosshair's own ray goes through bodies and meets only the arena, so without that point the aim lands behind what
  is aimed at (23 to 34 studs past a range dummy, measured). Two builds the user sent back: looking only round the
  aim point threw at the Witch herself; taking the first body along the head's line took the one in front of the
  aimed one, which a camera above her sees past. With no gun in hand there is no point on a body, and the line
  decides. **And it goes where its splash does most** (the user's: "it should still throw it in the best spot to kill
  the most enemies"): with no teammate under the crosshair, the client sends the middle of the monster near the
  crosshair whose splash reaches the most monsters (`AreaAimCore`, as the bursting guns aim), the monster under the
  crosshair kept in the splash. Else the most hurt teammate by share of health (a
  teammate before the Witch on a tie), else the nearest teammate to the crosshair,
  else the Witch: a press always throws. **Aimed at her own feet** (the crosshair's point on the floor within 3.5 studs
  flat of them, 2.5 over or under: she looks down at them), it goes to her, over a teammate only loosely near the aim
  (the user's, 2026-12-08: "it should be able to heal herself"). 35 health back (70 at level 6), **to every player and
  structure in its splash by how near** (`WitchCore.SplashHeal`: all of it within 1.5 studs of where it smashes, a
  structure's edge, falling evenly to a quarter at the splash's edge, none past it: 35 at the middle, 25 at 4 studs,
  9 at 8; the user's, 2026-12-08), so a bottle on a monster beside the Witch heals her too. **Its splash burns every monster within 8
  studs of the teammate** for 40 (55 from level 3, 80 and 10 studs at level 6) and shoves it 4 studs back, as a
  healing potion burns the undead (the user's, 2026-12-05). It splashes where the teammate was if they went down. The bottle flies 0.4 s and 1/110 s a stud
  more (at most 0.85) on an arc 2.5 studs and 0.14 of the way high, following the teammate, and heals as it smashes on
  them. **Empowered** (a Midnight Ride): free, back every 0.4 s, two bottles a throw 0.12 s apart, the second to the
  next most hurt, from her other hand; **with nobody in reach hurt, both go at the monsters** (the user's,
  2026-12-05: healing nobody needs is wasted): the first at the monster under the crosshair or where its splash burns
  the most, the second where its own splash burns the most of the monsters the first's does not reach.
- **Cauldron** (E, $60, 18 s): called down where she aims (40 studs at most, onto floor bodies can reach), it falls
  34 studs in 0.55 s and lands on what is within 7 studs (BlastRadius): 45 damage and thrown 9 studs out past it. Then
  for 10 s every hurt teammate whose feet are in its 14-stud ring heals 10 a second (every 0.5 s), and every second
  each monster in the ring takes 30 and is tossed up and thrown out to 4 studs past the ring (a boss is boiled where
  it stands). One a Witch: the next replaces it. **It has no health yet**: monsters attack no placement but barricades,
  and its ring heals structures as it heals teammates ("Heals structures too", above).
- **The broom she always rides** (2026-12-05, after the user's "the witch should always fly on its broom and the
  ultimate raises it"; `Client/Utils/rideFx`, numbers in its `Tune`; seen in ror on a stand-in, not yet played): every
  client seats a Witch astride (`BodyPoseController.Seat`: thighs 1.1 rad forward and 0.38 out, sitting either side
  of it) and carries her body in the broom's hover (`BodyPoseController.SeatOf`, `rideFx.SeatPose`):
  lifted 0.5 studs, bobbing 0.12 studs 0.62 times a second, banked
  into her turns (0.2 radians a radian a second of turn, toward a sideways push and drift, at most 0.55, 1.35 times
  that flying) and pitched up a climb and down into a push forward, on springs that overshoot once, swaying a little
  standing. The broom is welded to her root in that same frame, turned with her legs toward the walk as legs on foot
  are, so a turn reads exactly as it does without it (the user's, 2026-12-05: the seat had locked the legs to the
  root, which an unarmed body turns gradually, and it felt slower). **Holding nothing, her hands are on the stick by
  its knob and she leans over it** (chest 0.5 rad forward, head 0.34 up; `Aim.Grip`), eased in and out as a tool
  comes and goes. **Her body idles** (the user's: not only the broom moving): she breathes, her legs swing slowly
  together (out of step they read as a walk: the user's), every few seconds she looks round and back, and now and then
  shifts in the seat; going, her legs sweep back a little, a hop swings them back and a landing on. Its glass heart
  hangs as a pendulum, straight down however the broom tilts, swinging out as she starts, stops and turns. Her brush sheds sparkles by how fast she goes
  (`Hover`), her steps are hushed (`FootstepsController.Hush`), a jump throws its nose up with a puff and sparkles
  (`Hop`, cue BroomHop) and a landing bounces it on its lift spring by how hard she came down (`Hop`, BroomLand). Her
  first body summons it in a puff beside her (`Poof`, BroomSummon) and it swoops under her; a class changed away puffs
  it out (BroomGone).
- **Going down throws it** (the user's, 2026-12-05: "we can try an animation"): her body bursts into its bricks as
  every body does (`reviveFx`), and the broom is kicked out from under her (`Buck`: a white-hot heart, a pale frame,
  straws torn out, cue BroomBuck), flung 10 studs on and 21 up, flipping end over end, rolling, sputtering sparks and
  grey smoke out of its brush in spurts (`Sputter`), falls at 62, clatters on the floor (`Clatter`, BroomClatter,
  twice at most), settles on its side and skids with dust, its glass heart flopped over, and lies there breathing a
  mote now and then. Her next body, once it shows (a revive is built from the pile first), calls it back: the charm
  flares (`Wake`, BroomWake), it rises, rights itself and flies to her on an arc, twirling once about its length, she
  sits as it arrives (0.18 s before), and it bounces under her with a small heart over her head (BroomCatch). Further
  than 60 studs off it is summoned again instead. A body gone with no down leaves it waiting where it was, bobbing.
- **Midnight Ride** (G, 90 kills): the broom crouches and climbs over 0.55 s (`Mount`, cue RideRise), then 8 s riding at 34 studs a second, held 11 studs over the floor
  under her, steered toward where her camera looks (`WitchCore.Steer`: at most 150 degrees a second, eased onto the
  aim, a turning circle of about 13 studs) and brought down over its last 0.6 s; her own client flies the body
  (`Steer`, the root's climb), and the hover banks the broom harder through her turns and noses it up her climb.
  Landing, she sits up a moment and the broom bounces (`Dismount`, RideLand). Her hands keep her gun:
  she shoots as she flies. **The first pass** leaves as the mount ends: a wave at 120 studs a second from where she
  took off, healing every standing teammate to full as it reaches them (the Witch too), however far, and every
  structure (a defense, a Gargoyle's statue) to full as it reaches its footprint (the user's, 2026-12-08). **Her sparks** heal
  every hurt teammate but her within 12 studs of the floor under her 12 a second, and every hurt structure whose
  footprint is. Potion Toss is empowered meanwhile
  (above); kills do not fill the meter while she rides.
- **Not built**: sounds (every cue is named under `Sounds.Abilities` and silent until its listening round: PotionThrow,
  PotionSmash, PotionHeal, PotionBurn, CauldronCall, CauldronFall, CauldronSlam, CauldronBoil, CauldronSpit, RideRise,
  RideWave, RideHeal, RideLand, BroomHop, BroomLand, BroomSummon, BroomGone, BroomBuck, BroomClatter, BroomWake,
  BroomCatch), the class's icons, the cauldron's health, the numbers' balance, and the classes screen's copy of the
  body (drawn standing, with no broom).
- **Uploaded 2026-12-05** (the user's word), by group 34796361: the Healing Potion, the Broom and the Cauldron (3
  Models holding 12 meshes, 6 maps: `Assets/models/Abilities/Witch/asset_ids.json`), built into
  `Assets/models/Abilities/witch_models.rbxm` and mapped by Rojo to `ReplicatedStorage.Models.Witch` in both places.
  The Lobby place has them (0 of 12 MeshParts blank, after Rojo's live sync first made all 12 blank: the empty-root
  trick, Models.md 22) and the effects (`witch_effects.luau`), saved. The Game place has both since 2026-12-05 (effects run in
  and saved; Rojo's models read back id for id, 0 blank MeshParts in the edit DataModel). Cast in a Lobby playtest through the network (not
  a key press): all three drew and dealt with no error; the flight itself (the caster's own press) was not tried.

## Mandrake (carries the team by growing a garden)

Called the Bog Monster until 2026-12-09 (the user's: every class but the Human is a monster, and none says so in
its name). Its code keeps the old identifiers (`EClassesIds.BogMonster`, `BogCore`, `Models.Bog`), as a gun keeps its
pack names, and the files under `Assets/` written before the rename still say Bog Monster.

Its bundle's movement is to be the Toad Ride; the class's own look is the Spitter Shoulders (PlanCosmetics.md section 8).

Designed 2026-12-05 as the team's builder; **reworked 2026-12-08** (the user's): Bloom, the Q that mended anybody's
placements, is gone, and **the Witch heals structures instead** (her section: both classes' placements are alive, a
plant and a stone creature, so her heals fit them); the new Q is roots that drag a crowd into a giant mouth. Survive a
Million Monkeys' Engineer places as many turrets as he can pay for; this takes that job in its own fantasy and names (a
goblin with a Repair hammer and an Overdrive was "too much like the engineer", the user's). **Every player of the
class wears moss over the shoulders** and vines wound round the arms, a drip of swamp water at the feet.

- **Q: the giant mouth** (name still to pick: Big Bite, Gulp). Picked by the user 2026-12-08 after "Root Pull" alone
  (roots that only bunched a crowd for others' blows) was "underwhelming": an ability needs its own payoff, never only
  a setup. Beats:
  1. Aimed at a crowd, it goes where its ring catches the most (`AreaAimCore`, the body under the crosshair kept in).
     The floor cracks in a ring (about 12 studs, proposed) and roots burst up under every monster in it, hook them and
     drag them hard to the middle (about 0.6 s, proposed; `EnemyMovementService.Carry`, capped at its 150 studs/s),
     floor slabs breaking along each drag (`brokenFloor`).
  2. As the knot closes, a giant pair of Spitter Pod jaws bursts up out of the floor round it, leaves and dirt flying.
  3. The jaws snap shut on the whole knot (the crunch shakes the camera). What dies is swallowed and pulled under
     (`Client/Utils/sinks`, as the Lich's hand does); survivors are chewed a beat, then spat out flying
     (`Client/Utils/launches`), hurt and slowed. A boss is not dragged nor swallowed: the jaws come up under it and
     bite it hard.
  4. The jaws sink back, leaving a green swamp pool that slows monsters for a few seconds and a ring of broken floor.

  **Good with no pods at all** (the user's): it is a whole kill move by itself. With pods, every pod in reach of the
  ring turns and bites the knot too: a bonus, never the point. With no monster near the aim it still cracks the floor
  and the jaws snap where aimed (a press always acts). Known clash, accepted: the Skull Staff's sixth cast is also a
  giant mouth that swallows what it kills, but it chomps forward along the aim where this drags a ring in from the
  floor and bites up out of it. Turned down: a giant thorn tree through the knot (too close to Corpse Lance's spikes).
- **E: Spitter Pod.** Toss a seed and a snapping carnivorous plant bursts out of the floor, spitting thorns at the
  monsters in range. Ranged (the user's: distance gives the better fantasy). It costs Gold on a cooldown of about a
  second, so Gold is the main limit (a cap a player too: "For it to be wanted"). It has health that monsters chew
  through, and levels with Gold as DefenseService's turrets do (3 upgrades: 4 looks).
- **Ult: Overgrowth.** The floor round the team bursts into jungle (leaf bursts and `brokenFloor` roots: no jungle
  models) and **every pod of his is mended to full at once** (his own plants only: mending anybody's placements is the
  Witch's now). For 10 s every pod spits twice as fast, and **Spitter Pods cost nothing and sprout at once**. "Every
  plant grows to twice its size" is on hold: writing `Size` on 30 skinned pods at once is 30 cluster rebuilds at the
  start and 30 at the end (performance below); either they grow a few a frame from the nearest out, or they keep their
  size and the jungle's bursts carry the moment. Pick after the fastcluster probe has measured it.

Combo with the Witch: she heals the players and his pods; his mouth bunches the crowd for her splash and everybody's.

**As built (2026-12-08)**, the Q named **Big Bite**. Numbers in `Shared/Core/BogCore` and the three data files; the
server's leaf `AbilityService/Pods` (pods as the field's wards, so monsters route round them and bite them as they do
barricades, healed by a Witch through `Structures`), its kinds `SpitterPod`, `BigBite`, `Overgrowth`; the client's
`Utils/podFx`, `biteFx`, `bogFx` and the kinds of the same names (Animations.md 49, VFX.md 82).

- **Spitter Pod**: Gold on a 1 s cooldown (30, climbing as the Stone Ward's does: step 8, growth 1), at most 8 a
  player (the 9th withers the oldest; 12 until the balance of 2026-12-08, Balance.md section 15); 80 health, thorns of
  16; the seed lands in 0.5 s and the pod spits from 0.95 s after. **Aimed at one of your own pods, E feeds it
  instead**: a level for 300 / 700 / 1,500 Gold (60 / 120 / 220 until the balance: Gold is the main limit), paid even
  while Overgrowth makes the seeds free (a kind's `Price`), whole again. Levels 1 to 4: 1 / 2 / 3 / 4 thorns a spit (each at its own body), every 0.9 / 0.8 / 0.72 / 0.62 s, health x1 /
  1.5 / 2.1 / 2.8 of the ability's (grown with the wave), thorns x1 / 1.15 / 1.3 / 1.5, reach +0 / 3 / 6 / 9. A thorn
  is dealt where it lands (150 studs a second after the clip's Fire); only a body in sight of the mouth is spat at.
- **Big Bite**: 45 Gold, 12 s; every non-boss body within 12 of the smart aim (the nearest 24) dragged into a knot
  (0.22 to 0.8 s), the snap at 0.88 s (180, a boss there 4% of its health), two chews of a fifth of it, the living spat
  out (shoved 9 plus twice their distance, tossed, slowed to half for 2.5 s) at 1.66 s, a swamp slowing to 0.55 for the
  Duration (4 s). Every pod of the caster's within 30 of the knot spits a whole volley into it on the snap.
- **Overgrowth (reworked 2026-12-08, the user's: "too little of a thing ... like Heimerdinger's ultimate", a big turret
  while still healing and making the others better, the pods changing colour and a little bigger)**: 105 kills, 12 s.
  The floor rumbles where it is aimed (40 studs) and a **giant pod** erupts there (the overgrown level 4 drawn 3.2
  times, about 23 studs), roaring, and slams its head down (5 times its thorn's damage on everything within 10, thrown
  out); it stands as a ward of 1,500 health (grown with the wave) that monsters bite, spits 6 big gold thorns (30 each)
  every 0.42 s, turning to them, and lobs a glob of sap every 1.7 s at the thickest crowd in 46 studs (4 times a thorn
  within 7, slowing to 0.55 for 2 s); it collapses into the floor when it is over. Meanwhile every pod of the caster's is
  mended, **overgrown** (drawn as `Pod<level>Overgrown`: a fiery head, emerald stalk, gold sap, 1.2 times its size,
  gold thorns), spitting twice as fast and a quarter harder, and Spitter Pod is free, back every 0.35 s and sprouts at
  once.
- **A pod turns before it spits** (the user's: a spit went to bodies behind the plant): the server keeps each pod's
  stalk turn and makes its thorns wait for the turn to a new body (9 radians a second, the giant 4.5:
  `BogCore.TurnSeconds`), every client turning the stalk on the same timing; a pod prefers bodies it need not turn far
  for and a volley's thorns go only within 0.6 radians of its first.
- **Performance as built**: pods look for bodies only when they can spit (at most 28 candidates and 6 sight rays a
  spit), every thorn of a frame is one Field.Damage an owner and damage, every spit of a frame one unreliable PodsSpat;
  on the client a rig done with is parked and reused (never destroyed while its level keeps 14), only the nearest 28
  pods within 150 studs (both times the graphics scale) play clips, bones and the surface's Color are the only writes
  on a standing pod. Measured in a Game playtest: four pods killed 16 of 29 round 1 zombies in 6 s (40 damage calls),
  Big Bite hooked a packed crowd of 24 and killed it. Not benched: 48 pods beside 255 bodies.
- **What the class wears (modelled 2026-12-08, the user's: "vines around the player arms and spitters as shoulder
  pads"; uploaded and in the game the same day, moving: Models.md section 73)**: `Assets/models/Equipment/blocky/make_spitters.py`,
  Models.md section 73. A pod on each shoulder as its pad (the bulb capping the shoulder, the pod's own head on a neck
  in its cup, looking out along the shoulders' line so it only rolls as the arm swings), its two roots wound down the
  arm as vines with thorns, leaves and a bud of sap at the wrist; each head and each jaw a moving group with its
  limits; paintable in four slots (Head, Vines, Leaves, Sap). It took the place of the plan's moss over the shoulders.
  In the game as the Spitter Shoulders cosmetic, owned with the class; the heads breathe, snap at kills and play each
  cast (`EquipmentWearController/Spitters`). Left: its sounds (six silent `Spitter*` cues).
- **Not done**: the class's icon and cards (the pod stands in), the balance bots (`tools/lune/classes.luau` does not play it),
  how a player unlocks the class (`classes pick bogmonster` on the console). Its sounds shipped 2026-12-09 (33 cues,
  the worn shoulders' six included: `Assets/sounds/Review/BogMonster/README.md`).
- **The giant's own model (2026-12-08, the user's: "bigger and more powerful than the others ... only one of this, we
  will use the head for the bite ability")**: `Assets/models/Abilities/GiantPod`, Models.md section 72. The pod grown up
  (30 studs tall, 1,460 triangles, 21 bones; round 2 the same day took off a gullet of sap under the chin, "too
  goofy", and 400 triangles): a hollow mouth with gums, a tongue and a second row of teeth, pincers that
  close from the sides, a hood of petals on three bones, a trunk of three stretches,
  two vines ending in buds of sap (the mortars its globs leave from). Its head alone is a file of its own for Big
  Bite's mouth, in the pod's plum; the whole plant is in the overgrown colours. Rigged, clipped and uploaded the same
  day (Animations.md 50): the ultimate is this giant (`Models.Bog.Giant`), its buds filling balls of sap and throwing
  them (VFX.md 82, round 4), and Big Bite's mouth is its head (`Models.Bog.BiteHead`). Not passed by the user.

**For it to be wanted:**

- **Monsters must attack turrets.** Today melee bodies bite only barricades (`EnemyMovementService`, the barricade
  field); a turret is hurt only by blasts, slams and boss rams (`EnemyAttacksService`, `BossService` through
  `DefenseService.GetInRadius`). Turrets become targets as barricades are: they join the one barricade field, so the
  flood does not grow with their count (but the field is flooded again on every place and remove,
  `refreshBarricadeField`: a pod a second is a flood a second, to measure).
- **The mouth's knot sets up every splash in the team** (a Boulder, a Grenade Launcher, the Ghost Axe, Shatter).
- **A cap a player, not "almost infinite"**: proposed about 12 pods a player, the 13th withering the oldest (as a
  ninth Gargoyle statue crumbles the oldest, Overgrowth's free pods too), and a cap a match. Bench it beside 255
  bodies before picking (`TDefense.MaxPerPlayer` is 4 today).

**Performance** (worked out 2026-12-08 from `DefenseService` and the Gargoyle's estimates; nothing measured yet):

- **Server, cheap.** A turret searches `EnemiesSpatialHash` only when it can fire: 30 pods at 2 shots a second is 60
  searches a second. Each shot today is its own `EnemiesService.Damage` and its own `Defenses.Shot` event (120 a
  second under Overgrowth): gather a tick's pod shots into one `DamageMultiple` and one batched shot event.
- **Client triangles**: a zombie is about 500; the pod's budget (below) puts 30 pods at 8k to 15k, a Gargoyle's 8
  statues at about 15k. Only the nearest pods animate (`EnemiesController`'s rule, scaled by
  `GraphicsQualityController.Scale()`); the rest hold their pose.
- **Never place or destroy a skinned mesh in the scene by the dozen** (measured 2026-12-07: 3 to 4 cluster rebuilds a
  new one, ~4.6 ms a destroy): a withered or destroyed pod is parked and reused, as enemy rigs are (`retireRig`), or a
  pod a second hitches every second. An upgrade swaps the mesh: one rebuild, rare, fine. No `Size`, `Transparency` or
  glow writes on pods after they are up.
- **Thorns and the mouth's roots go through `fxBudget`**, pooled, thinned with distance.
- **The Witch healing 10 structures** is one radius check and one event on the server and 10 effects, each laid once,
  on the client.

**Rare, with no passive** (the user's, 2026-12-06): the one rank left free below Epic, and Survive a Million Monkeys'
Engineer is Rare as its Medic is Uncommon (the Witch). No passive keeps a big kit from growing, and a class the team
wants should be common in a match. How a class that is not in a bundle is unlocked (a Gems price?) is still to pick:
today only bundles and the console's `class pick` give one.

**Models it needs** (the method agreed 2026-12-08; **the Spitter Pod's four levels modelled the same day**, round 2,
not yet passed by the user: `Assets/models/Abilities/SpitterPod`, Models.md section 68; one look through all four levels,
226 / 309 / 426 / 498 triangles on 7 bones; no rig, no clips; **the seed modelled the same day**, not yet passed
by the user: `Assets/models/Abilities/SpitterSeed`, Models.md section 69). Only one creature, the plant, and the worn moss and
vines: the seed is a small part, the thorns, roots, swamp pool and jungle are effects, and the giant mouth is the pod
drawn big.

- **Style and budget**: the bosses' flat style (a plant with a mouth reads as a creature), built as the Gargoyle's
  statue was (Models.md section 57: a generator on the giant skeleton's hull kit, a mesh a piece, flat colour from one
  map, pieces joined on shared corners, a whole face or a socket). Triangles counted by the build against:

  | Model | Target | Made of |
  | --- | --- | --- |
  | Spitter Pod, level 1 | about 250 | stalk a stack of 6-sided rings (12 a segment), head two jaw wedges, a few teeth as small pyramids (4 each), 3 leaves as thin boxes |
  | Spitter Pod, level 4 | about 500 | more teeth, more leaves, a thicker stalk, spikes |
  | Seed | 166 (modelled 2026-12-08, Models.md section 69; "about 24" was written before any picture of it) | one rigid part off the pod's colour map, thrown point first, gone as the bud breaks out |
  | A root (the mouth's) | 159 and 77 (modelled 2026-12-08, Models.md section 70; "about 50" was written before any picture of it) | one rigid part a look, pooled: the Crook that hooks a body, the Claw that stands round the mouth |
  | Spitter shoulders (worn; "moss and vines" before 2026-12-08) | 1,396 for both arms (modelled 2026-12-08, Models.md section 73; "small" was written before any picture of it) | the equipment kit, 0.125 studs a pixel: a pod's bulb and head on each shoulder, its roots the vines down the arm |

  No face where the camera never goes (under the bulb, inside the jaws where the teeth cover it), and the build prints
  the count of each model before anything is shown.
- **The Spitter Pod** (`Assets/models/Abilities/SpitterPod/`, a generator and its `views.py` beside it): one table of
  numbers, **3 or more looks side by side for the user to pick first**, then the 4 levels from the picked one (bigger,
  more teeth and leaves). **One skinned mesh on about 7 bones** (Root, two stalk bones, Head, Jaw, one or two for the
  leaves: a bone only for what moves), **one skeleton for all 4 levels** so one set of clips plays on each: `Sprout`,
  `Idle` (a sway), `Spit` (the jaws snap), `Hurt`, `Wither` (Sprout backwards), and the mouth's `Bite`. Its looks by
  level are meshes of their own on that skeleton. Checks as the statue's: no piece that changes shape between poses,
  pieces of different bones that go through each other printed, winding checked before upload.
- **Growing out of the floor with no Size or Transparency write**: the stalk's rings each a little narrower than the
  one under it, so in the bud pose they slide inside each other like a closed spyglass; the leaves fold up round the
  closed head; the whole bud sits in a bulb whose bottom half is always under the floor (about half a stud, less than
  any floor part is thick, so a pod on a deck never shows under it). `Sprout` opens it on its bones: the head pushes
  up out of the bulb, the rings slide out one after the other, the leaves unfurl last. The floor breaks as it comes
  (`brokenFloor` chunks in the floor's own colour, a puff of dirt through `fxBudget`): the seed lands, the floor
  cracks, the bud pushes through the crack.
- **The giant mouth** is the level 4 pod drawn big, its `Size` set once when it is pooled (one a caster), never written
  again; its `Bite` clip: jaws open coming up out of the floor round the knot, snap, chew, spit, sink. A single big
  object sized once costs one rebuild; only many at once was the trap.
- **The roots** (**modelled 2026-12-08**, not yet passed by the user: `Assets/models/Abilities/BogRoot`, Models.md
  section 70: bark, thorns, moss and a crack of sap, each look one rigid part that comes out of the floor whole; a
  root stands on the mouth's side of its monster and hooks over its back, so dragging the root drags the body, which
  may replace the Beam below): each a curl of blocks that bursts up under a body and hooks it (kitLayers, pooled); the drag is a line
  of bark-coloured stud texture stretched from the hole to the body, a Beam whose attachments move (free to write);
  slabs broken along the drag (`brokenFloor`). Laid once, written only as they move.
- **The swamp pool**: an effect, the Poison Flask's puddle in bog green.
- Not models: the drip at the feet, the class's emblem, the cards (the pod for Spitter Pod, the jaws for the Q, the
  jungle for Overgrowth), Overgrowth's jungle (leaf bursts). The Spirit Bolt Turret's model is not reused; its data in
  `DefenseService` gives the pod its levels and health.
- **Order of work**: the pod's looks to pick, its 4 levels, the rig and `Sprout` (filmed with ror from where a player
  stands, then the rest of the clips), the root, the worn moss and vines; then the kinds (`SpitterPod`, the mouth,
  `Overgrowth`), monsters biting turrets, the Witch's structure heals, the bench of the cap.

## Gargoyle (crowd killer through its statues)

Designed 2026-12-06, the placing class the Mandrake mends for (the user's pick over a Golem pulling up stone
pillars and a Mummy standing up sarcophagi). **Epic, so it has a passive.** It places walls of stone, and its walls
are its damage; it pairs with the Witch: the Gargoyle builds, her heals mend (Bloom, the Mandrake's mending Q, was
given up on 2026-12-08).

- **Passive: Stone Heart.** A monster that bites one of your statues, or you (the user's, 2026-12-07: "he himself is
  a gargoyle statue too"), has stone chips knocked off it and is slowed, seen every time it bites.
- **Q: Stone Ward.** A gargoyle statue drops out of the sky where you aim, shoves the monsters it lands among back and
  blocks the way: a barricade with health (melee bodies already bite barricades), so it is chewed and the Witch's heals mend it.
  With nowhere to stand it, it still drops and lands as a blow: a press always acts.
- **E: Shatter.** Every statue of yours cracks and fires stone shards at the monsters round it.
- **Ult: Awakening.** Your statues' eyes light up, they come alive and swoop onto the thickest crowds. For 10 s
  **Stone Ward is free and lands at once**.

It keeps the kit's rules: no turrets (the Mandrake's), nothing that holds a body in place (the Foam Cannon's), no
leap (Pounce's and Frenzy's).

**As built (2026-12-06)**, numbers in `Shared/Core/GargoyleCore` and `Data/Abilities/StoneWard`, `Shatter`,
`Awakening`; class `Data/Classes/Gargoyle` (id 6, Epic, no bundle: the console's `class pick` gives it):

- **The statues are a leaf** (`AbilityService/Statues`): Stone Ward drops them, Shatter fires them, Awakening flies them,
  the Stone Heart answers their bites, and no kind reads another. A standing statue is a **ward** of the field's
  (`TField.PlaceWard`, `RemoveWard`, `WardSpot`): in a match `DefenseService.PlaceWard`, a barricade with no model of
  its own (blocks its 2 x 2 nav cells, sits on the cells' corners, is the barricade field's source, takes blasts and
  boss rams, and each bite is told to it with its biter: `DefenseService.Damage`'s new third argument); in the range a
  wall that blocks nothing. **A statue never breaks by itself** (the user's, 2026-12-06): only bitten through, or a
  ninth's replacing it. Every client draws them (`Client/Utils/statueFx` on
  `gargoyleFx`, the kit `Effects.GargoyleFx`, Assets/effects/gargoyle).
- **Stone Ward**: 30 Gold (+8 a cast, the step growing 1 a cast), 5 s, reach 60. Falls 0.55 s from 46 studs holding its
  Land clip's first frame, lands as a blow (70, 9 studs, tossed and shoved out), stands with 300 health times the wave's
  blows (`TField.WaveScale`: as long against wave 45's bites as wave 1's), facing away from its Gargoyle. Nowhere
  to stand: it lands as the blow and crumbles. A ninth breaks the oldest. Empowered: 0.2 s drop, free, back in 0.5 s.
- **Shatter**: 40 Gold, 8 s. **The Gargoyle always shatters too, and so does every statue awake** (the user's,
  2026-12-08: cast in Awakening it had shattered the player alone). On the Fire beat (0.48 s) the Gargoyle throws 4
  shards out of their own chest (grit drawn in as they gather, a burst, a shock round them), then each landed statue,
  nearest them first, 0.06 s apart, throws 5 (70 each), one a body, nearest first within 30 studs of where it is
  (`Statues.Where`: its plinth, or where its flight or swoop has it); spares land round it; dealt 0.3 s later as they
  arrive. One on its plinth plays its Shatter clip; one in the air hunches on a spring as it gathers and is kicked back
  and up on Fire, its wings and arms thrown open by the Shatter card's pose over its flight's clip, the air it throws
  blowing the floor under it (`statueFx` AIR_*).
- **Awakening**: 96 kills (90 until 2026-12-08: Balance.md section 15), 10 s. **Casting it makes every statue of its Gargoyle's whole again** (the user's,
  2026-12-06: `TField.RestoreWard`). Each stone statue wakes 0.12 s after the last; each hunts the thickest unclaimed crowd
  within 70 studs of its plinth (a boss counts as 6 more), flies there at 55 studs/s when over 26 away, swoops (260 in
  11 studs, tossed and shoved), chains to the next on the clip's Chain beat, flies home and settles when time is up.
  Asleep or awake it cannot be bitten through while off its plinth (bites take nothing then). **It brings its
  Gargoyle's statues up to 4** (the user's, 2026-12-08, so it is never weak with none out): with 2 out, 2 more crash
  down in a ring 9 studs round them, facing out, 0.35 s after the cast and 0.14 s apart, each landing as their
  leveled Stone Ward's blow and waking as it lands (as does one still falling at the cast).
- **Stone Heart**: a bite on a statue costs the biter 14 (in the owner's name) and 55% of its speed for 2.5 s; every
  client sees chips fly into the biter's face and the statue knocked (Hit, HitLeft, HitRight by where the biter is).
  **A bite on the Gargoyle costs the same** (2026-12-07): every monster's blow aimed at them, the hurt window's too
  (`CharacterService.OnStruck`; in the range each biter's blow), through `AbilityService.Struck` to the passive, which
  counts it as a bite from a living non-boss whose feet are within `GargoyleCore.Heart.REACH` (8, past its half width)
  and `HEIGHT` of the Gargoyle's middle: a spit or a warned area from afar breaks no teeth. Every client sees chips off
  their chest into the biters' faces (`Abilities.GargoyleBitten`, `statueFx.CharacterBitten`, the `StatueChip` cue).
- **Sounds**: shipped 2026-12-07 (Sounds.md, the Gargoyle class; `Assets/sounds/Review/Gargoyle/`), with a wingbeat on every downstroke and a brake on a flight's stop.
- **Its wings and flight** (2026-12-07, round 2 the same day, played in a Lobby playtest by probe; Models.md 62,
  Animations.md 46, VFX.md 78):
  every Gargoyle showing its wings wears them (`Marks`) and flies on them instead of walking, a stud over the floor as
  the Lich and the Witch do (drawn only), the wings beating on the body's own clock and never stopping
  (`BodyPoseController/Wingbeat`: slow hovering, harder going, fastest in the air, one hard stroke flared on a stop and
  a landing), an upright bat's and a dragon's stroke (a high V, then down and forward round the body with the hand folded forward on its skin's crease, up folded), the hand trailing the arm, the body bobbing on each downstroke, its
  steps hushed. Each downstroke
  is heard (`StatueFlap`) and blows the floor's dust out under it; a hop is `StatueLeap`, a push off `StatueWings`, a
  landing and a stop `StatueBrake`. The casts move them (Stone Ward a hard stroke, Shatter clenched then thrown open,
  Awakening raised wide), and so do a blow and a kill. SHOW / HIDE takes the wings off and the body walks.
- **A statue's health is its stone's shade** (the user's, 2026-12-08): `Abilities.StatueWorn` tells every client in
  twentieths, `statueFx` eases its SurfaceAppearance's Color (the one free write, VFX.md 76) down to `WORN_DARK` at
  none left; made whole by an Awakening it lightens again, shedding dust and grit.
- **Not done**: the class's emblem and passive icon (Human's stand in); the bench of 32 statues awake beside a crowd. Numbers set against the other classes on 2026-12-07
  (Balance.md section 15).

**Models it needs** (the statue modelled 2026-12-06, round 2, Models.md section 57: `Assets/models/Abilities/Gargoyle`,
in the user's Blockbench, not uploaded; the rest not made). **As built it is ONE skinned mesh on 18 bones, 1,915
triangles, with four perched poses of the one mesh so no two statues need stand alike, and the same model from the
moment it lands to the moment it is destroyed** (the user's, 2026-12-06: no looks of damage; how a player sees which
statue needs healing is the game's to show, not the model's) (the user's, 2026-12-06: the ultimate
wakes every statue, "make sure it's the most optimized it can be"), not the pieces a bone each that the lines
below first asked for.

**8 statues a player** (the user's, 2026-12-06, from an estimate: 32 in a match of four Gargoyles). A ninth crumbles
the player's oldest, during Awakening too: its free, instant Stone Ward would otherwise put dozens down in 10 s. The
estimate, from the A13 phone captures (`performance/ingame-2026-11-08`) and the statue's counts, not yet measured in
the engine:

- **Standing**, a statue is only drawn (no Animator, no Highlight, so the 255 cap is untouched): 1,595 to 1,984
  triangles, about 4 zombies. 32 is about +50% on a full crowd's triangles, 60 doubles them.
- **Awake**, about 0.02 ms of the A13's Animator step a statue (0.011 ms measured an animated body, 18 bones against
  a zombie's ~10): 32 is about 0.6 ms, the phone's whole capped enemy animation again. The swoops' and slams' effects
  (craters, shards, server-moved bodies) are the bigger spike and go through `fxBudget`.
- **Only the nearest awake statues play clips**, as enemies do (`EnemiesController`'s animated set, its distance and
  count scaled by `GraphicsQualityController.Scale()`): the rest swoop as a rigid pose moved by their Root alone.
- Shadows stay on: the Low tier already turns `GlobalShadows` off, so turning a statue's off would cost only the
  players who asked for the best graphics (the user's, 2026-12-06).
- Still to do: bench 10, 30 and 60 standing and awake beside a crowd in Studio once the statue is exported.

- **The statue**, the class's main model: a crouching gargoyle on a plinth, wings folded, claws over the plinth's edge,
  snarling, its eyes and cracks what glows. In pieces posed by code (head, jaw, both wings, both arms, body, plinth),
  as the Lich's rigs are: one model stands still as a wall, cracks and glows before Shatter, comes alive in Awakening
  (wings spread, a roar, a swoop, a slam: poses, no second model) and falls apart piece by piece when it breaks.
  ~~It shows its damage~~ (chips gone and cracks in about 3 steps as its health drops: built, then taken out on the
  user's word, 2026-12-06: one model from start to destroyed), so a player sees which ones
  need healing. Its base is whole 2-stud cells (it blocks nav nodes as a barricade does), and it stands over a
  monster's head. In the bosses' flat style (a creature, not a prop): grey stone, the class's own colour in its eyes
  and cracks (amber proposed: violet is the Lich's, red the Witch's, green kept for the Mandrake and the Zombie).
- **Worn by every player of the class: stone wings** (the user's pick, 2026-12-07, from six pictures of demon wings;
  the Gargoyle bundle's since 2026-12-09, with Wing Flight; the class comes with horns and a tail of its own instead,
  lent the wings for each cast: PlanCosmetics.md section 8).
  Modelled the same day (Models.md section 62, `Assets/models/Equipment/blocky/make_wings.py`: a fan of four clawed
  fingers a wing that folds behind the back and opens to 13 studs, jointed at the shoulder and at every finger);
  uploaded and flown on the same day (above, "Its wings and flight"). First words: small stone wings folded high on the shoulder
  blades, or a crust of stone over the shoulders and forearms. The wings risk what the Witch's broom on the back did (it fought the guns carried
  there): rendered both and together, on an avatar with a gun on its back, for the user to pick.
- Not models: Shatter's shards and Stone Heart's chips (the brick bursts in stone), the landing (`brokenFloor`), and the
  cards (the statue for Stone Ward, cracked for Shatter, wings spread and eyes lit for Awakening). The emblem is to
  draw.
- **Order of work**: the statue (one look, the user's 2026-12-06: "make it how you think it would best for the style
  of the game"; as built: amber, the Stone Heart a gem in its chest, a ward stone in each face of its pedestal, no looks of damage, the poses
  `Perched` and `Awake`), then the worn mark, then the statue's export as one skinned mesh, its clips, and the bench of its limit.
- **Rigged and animated 2026-12-06** (Animations.md section 44: `Assets/models/Abilities/Gargoyle/anim`, films in
  `preview/clips`, FBX in `fbx/`; not judged by the user, not uploaded, nothing in the game). Thirteen clips on the 18
  bones: `Land` (Stone Ward's drop), `Hit` / `HitLeft` / `HitRight` (bitten), `Shatter` (its shards go on `Fire`),
  and for Awakening `Wake`, `Hover`, `Fly`, `SwoopLeft` / `SwoopRight` (a stoop onto the crowd, feet first, back up to
  the hover) and `Settle` (back onto the plinth and stone again), with `Crumble` and `CrumbleAir` for a statue
  destroyed standing or awake. The plinth is never moved by a clip; the game moves an awake gargoyle across the floor
  and the clips hold its heights. The four perched poses are bone turns in `clips.json`.

## Minotaur (carries the team by moving the crowd; the Minotaur bundle's)

Its bundle's movement is to be the Stampede; the class's own looks are the Horns and the Bull Tail (PlanCosmetics.md
section 8).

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
  is dealt as it lands (65 a spike, since 2026-12-07: Balance.md section 15): the floor cracks open in a crater where it comes up and it is driven up out of it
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
  The palm's blow: 200 (160 until 2026-12-07) on everything within 7 studs of the palm's middle (1.5 past it), the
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
  A swing deals 160 (140 until 2026-12-07; 190 and 240 by level) on a band 16 by 6.8 studs 10.4 ahead and rakes the
  survivors 7 studs aside; a slam 1.6 of it (256) round each fist (4.8 studs, 5.2 either side, 11 ahead) and throws
  them up. Where they are is told ten times a second (`DoomsdayGuardsMoved`), and every client carries them on between words. At most 4 guards stand in the place. **The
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
  `Assets/effects/lich/lich_effects.luau` is in both places, saved (2026-12-05), and Models holds 0 blank MeshParts
  in either place's edit DataModel (not yet counted in a playtest).
- **The Lich bundle** (`ShopCore`, 899 R$: the class, the Eye Book, the Phylactery, 2,000 Gems; the Skull Staff in the
  Eye Book's place from 2026-12-05, PlanWeapons.md section 3) is game pass
  2107970739 and its gift developer product 3740362909, created 2026-12-05 through Open Cloud **off sale**, as the
  Minotaur's are, until the classes are released. Their icons are the emblem over the Eye Book (`Assets/ui/store/
  make.py`: `pass_lich_bundle.png`, `gift_lich_bundle.png`; the book drawn crisp from the pack's model by `bbrender`).

### The Lich's own look: the glide and the bone crown (picked 2026-12-05)

The user: the Lich "feels super underwhelming compared to the witch and minotaur" (a broom; horns and a tail) with only
an aura. Flying was ruled out (enemies must reach every player, and flight is the Witch's Midnight Ride); of the ideas
offered (a glide, a floating crown, skeleton hands, a tattered mantle) the user picked **the glide and the crown**.
The aura stays as it is.

**The glide** (built 2026-12-05, rendered in ror, not playtested; the Lich bundle's since 2026-12-09, the crown the
class's own: PlanCosmetics.md section 8): every Lich floats instead of walking, on every
client, with the same floor, hitbox and speed as anybody (the body is lifted in the pose only).

- `BodyPoseController/Glide` (numbers in its `Tune`), switched on by the Doom passive's client (`Passives/Doom`,
  with the aura) through `BodyPoseController.Glide`; the steps are hushed (`FootstepsController.Hush`). Read off the
  root's own motion, which every client has for every body.
- The feet float 1.1 studs over the floor on a slow bob (0.14 at 0.5 Hz, under half of it at full speed), the chest
  swaying. The whole body tilts about the chest into its speed and its push (21 degrees on a start, back 11 on a stop,
  16 into a strafe), banks into a turn, and leans back as it climbs, on springs that overshoot and drift back (6.5
  rad/s, damping 0.42): a floating thing, not a walker.
- The legs hang as pendulums in the world's terms (the body's tilt taken back off them): one a little ahead of the
  other, trailing up to 28 degrees off the body on a start, swinging on past the hang on a stop, a slow wave down them
  at speed, out the other way of a drift, and their turn lags the body's. The walk and fall clips are taken off them.
  Holding nothing (the lobby), the arms hang a little ahead and out and trail the same way, lighter. In a match the
  arms are the gun's.
- A lift spring under it: near the floor it takes up the root's jolts (a stair floated up, a step off a ledge floated
  down), a hop throws it down a little with the chest back and the legs trailing, a landing dips it by the fall with
  a nod forward and the legs swung on. Hops and landings are read off the engine's velocity on the frame they happen
  (a smoothed one told a landing six frames late), and a jump's top is not the floor (it is slow for a moment).
- What it leaves (doomFx, the kit's `GlideToes`, `GlideWake`, `GlideLand`): soul fire and a drip at each toe, a wake
  of wisps and soul motes behind the legs as it moves, the feet's mist thicker with speed, and the mist under it blown
  out low as it lands, hops or pushes off from a stand. No ring, no flash, no sound yet.
- Checked: `lune run tools/lune/glide.luau "$PWD" [beat]` (a start, a stop, a strafe, jumps standing and running,
  stairs, a turn on the spot, a 10-stud drop: every peak, and the feet never under 0.47 studs from the floor);
  `Assets/effects/lich/preview_glide.sh` films it on a stand-in with the real module and effects, a camera following
  (`preview/glide/follow_back`, `follow_side`, `follow_armed`).
- **Still to do**: a playtest on a real avatar (the legs' and arms' angles were judged on the stand-in only); a sound
  round for the glide (it is silent: a soft hover, its landing and its push off).

**The crown is modelled** (2026-12-06;
`Assets/models/Equipment/blocky/make_crown.py`, Models.md section 53), from four pictures the user sent and in the
equipment kit's pixel, not the flat blocks the design below asked for (it is worn on a player, beside the Phylactery
and under the same rules as the horns): an iron band between gold lines, a violet stone in each of its four crests,
six bone tusks with violet points, and the soul crystal floating over the front crest, a group of its own to bob and
turn.

**The crown is built** (2026-12-06, filmed in ror, played in a Lobby playtest by probe; the user asked for it "the
most satisfying and juicier it can be"): uploaded with its glow mask (Models.md 53), worn by every Lich as a class
mark (`Data/Classes/Lich`'s `Marks`), moved by `EquipmentWearController/Crown`, its effects VFX.md 72. It floats over
the head on springs, burns at its six points, breathes its glow and light, and answers its Lich: every kill's soul
flies into its crystal, a cast hops and twirls it ablaze, the Doom mark landing nods it toward the body, a blow knocks
it, Doomsday lifts it high spinning and blazing until the guards fall, and it forms out of nothing as the body comes
in. Not done: sounds (none named), the classes screen's copy (worn still, at rest), anything when its Lich goes down
(it only stops burning).

**The bone crown** (designed 2026-12-05): a jagged circlet of bone floating over every Lich's head, turning
slowly, a cold violet soul flame on each point. It is the lich's sign and reads from behind and above, where the third
person camera sits all match.

- **Shape**: a band of bone just wider than the round head, square with its corners cut (Models.md 31 and 41: a wide
  round thing), five to seven points round it, uneven, the front one tallest, a violet crystal set in the band at the
  front (the Doom skull's crystal, never a skull: the Doom mark, the Trophy Belt and the Phylactery have those). Built
  in the bosses' flat style with the giant skeleton's bone and the class's violet (Models.md 42: one mesh a piece,
  colour from one map), its points stood IN the band, their corners meeting it.
- **Where**: floating about a third of a stud over the top of the head, a little tilted back, in one place whatever
  head piece is worn (it floats over them, as the horns overlap them). It follows the head's place and turn on springs,
  its lag eased and never clamped, and bobs out of step with the glide; it rides nothing rigid (a piece welded to the
  head shakes with every clip). In first person it is not drawn.
- **Effects**: lichFx soul fire licking up off each point (the aura's `Flames`, smaller), a mote now and then, its
  crystal glowing with the aura's breath. Thinned by the tier like every effect.
- **Order of work**: three or more looks of it from one table of numbers, rendered side by side on an R6 head from
  the floor's eye and from the third-person camera, the user picks; then the generator, its previews beside the
  glide's, and only on the user's word the upload by group 34796361. A worn piece (a helmet, the Rex Skull's hood)
  under it is checked from the side.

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
