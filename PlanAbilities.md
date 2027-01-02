# Classes and abilities (plan)

Each class has **2 abilities and 1 ultimate**, and a class above Rare a passive. **Built**: Human (every player's
class until another is picked), Witch (Uncommon), Mandrake (Rare, `Data/Classes/BogMonster`), Gargoyle (Epic),
Minotaur (Legendary), Lich (Mythic). Each is sold for Gems and in its bundle (`ShopCore`; console `playas
<class>`), but a class with a `TClass.LevelPrize` (the Dragon) is a level's reward: whatever sells a class asks
`AbilitiesCore.GemsPrice`, never `Price`. **Designed, being made**: the Slime and the Dragon. **Designed, not built**: the Zombie, Vampire, Ghost and Werewolf (below). How a class is added is "What it
costs to build" at the end.

For a built class this file keeps what it must feel like and the user's calls that constrain a change. Its numbers are
in its data files (`Data/Classes`, `Data/Abilities`) and its Core (`Shared/Core/WitchCore`, `BogCore`,
`GargoyleCore`, `BullRushCore`, `GhostAxeCore`, `FrenzyCore`, `LichCore`); how it is wired is Architecture.md's
AbilityService entry; its looks are VFX.md, Models.md and Animations.md (sections named under each class).

## The old Game place

Its 9 classes (Survivor, Scout, ...) were self-buffs where a number goes up and nothing happens on screen: not kept.
Human replaces Survivor as the starting class. Reusable work: Outbreak -> Zombie, Phantom -> Ghost, Reaper -> Vampire
(Soul Harvest already heals on kills). `research/Review-Combat.md` 1.2 has the old kits.

## The fantasy

Monsters hunting monsters: everybody starts Human, and unlocking a class reads as getting bitten or turned.

- **Players must never look like enemies.** In a crowd of 255 a teammate who reads as a zombie gets lost, and players
  keep their own avatar. A class shows as light touches (horns, a crown, a broom, wings); a full body change happens
  only in an ultimate, the moment people film.
- **Each class needs enemies of its family in the waves.** The roster is not themed yet.

## The rule for every kit

- **The ultimate arrives with a big moment, pays off right away, and boosts one of the class's abilities while it
  lasts** (the model: a medic whose Rescue van heals everyone to full, crashes through enemies and doubles
  Adrenaline). Its meter fills from kills, never a timer.
- Each class leans one way: it kills crowds, or it carries the team.
- No grenade abilities (a grenade is an upgrade card). **Turrets are one class's** (the Mandrake's Spitter Pod: the
  user's, 2026-12-05), never a HUD button of everybody's.
- **Support classes make the team want them** (the user's, 2026-12-05, after Survive a Million Monkeys' Medic and
  Engineer): what they make is used by the others (the Witch heals players and anybody's placements, the Mandrake's
  pods and the Gargoyle's statues), so a player alone with a placing class wishes for a Witch to duo with.
- **Aimed at means the body the crosshair is on** (the user's, two rounds on Potion Toss): the crosshair's ray goes
  through bodies to the floor behind, so a kind that picks a body sends the point on the body under the crosshair
  (`WeaponController.AimOnBody` through its `AimAt`), never the first body along the head's line (a camera above sees
  past the one in front).
- **A blow that bursts where it lands goes where it does most** (the user's: "the most smart aim it can be"): through
  `AreaAimCore`, counted where the shot really bursts, the body under the crosshair kept in the burst.
  `tools/lune/areaaim.luau` measures a new one before it ships.
- **A heal goes to players first and is never wasted** (the user's): a teammate under the crosshair before any monster;
  a heal with nobody hurt goes at the monsters instead; a healing blow can hurt (as healing burns the undead).
- **A press always acts** (the user's): an ability never refuses for lack of a target or a resource (no corpses, no
  room to stand a statue, nobody to heal); it does its least instead.
- **A thing that hunts is seen to travel**, steering while it moves, never turning on the spot or jumping to its
  target; work its reach out against where its targets usually stand.
- **Weapons move bodies, never hold them** (PlanWeapons.md section 2): a hold is for one rare big move on a cooldown.
- **A player's reach is drawn on the floor only where the player cannot tell where it lands** (the Ghost Axe,
  Frenzy's steered leap), never for what finds its own target in plain sight (the Lich's hand, the guards' blows).
- **A class above Rare (Epic, Legendary, Mythic) also has a passive** (the user's, 2026-12-04), one that shows on
  screen every time it acts, never only a number going up. The Witch (Uncommon) and the Mandrake (Rare) have none.
  The Lich's (Mythic) helps the whole team and is the strongest against bosses (the user's, 2026-12-05). The Zombie,
  Ghost, Vampire and Werewolf get one if their rarity is above Rare.

## Human (crowd killer, plus one utility)

Humans have no powers, so their power is gadgets. Built (`Data/Abilities/Decoy`, `FoamCannon`, `OrbitalCannon`).

- **Q: Decoy.** An inflatable doll of your own avatar that squeaks; every monster in range swarms it until it pops (a
  lure with its own flowfield: `EnemyMovementService.SetLure`). Pulls a crowd into a clump, or off a downed teammate.
- **E: Foam Cannon.** Expanding foam over a cone sets monsters as brittle blocks for a few seconds (they take extra
  damage; a stuck one that dies cracks into foam bricks). Untried alternative: a Net Launcher.
- **Ult: Orbital Cannon.** It **hunts** (a sky strike on a fixed spot would be Survive a Million Monkeys' Airstrike):
  a red dot and a faint guide beam, then a fat white-core beam slams down (flash, square shockwave, heavy shake), goes
  after the nearest boss in reach, else the thickest crowd, at a capped speed while the caster keeps shooting, and
  overkills what it touches (bursts into bricks, never ragdolls). It ends thinning to a line, embers left. It reaches
  the sky so everyone sees it.

Combo: Decoy clumps the crowd, Foam Cannon locks it, Orbital Cannon deletes it.

## Zombie (crowd killer through chain reactions)

Not built.

- **Q: Spit.** A lobbed glob of green goo infects what it hits: damage over time, and an infected monster that dies
  pops and infects those around it.
- **E: Pounce.** Leap onto a spot and slam it; each monster bitten on landing heals you. Same leap and slam as Frenzy:
  change it when the Zombie is designed.
- **Ult: Outbreak.** A scream, the ground cracks green, every monster in a wide radius is infected and turns on its own
  kind for 8 s; at the end every turned monster bursts at once, each burst infecting its neighbours. **Spit has no
  cooldown** during it. Needs monsters that fight monsters (new targeting work).

## Vampire (crowd killer who keeps the team alive)

Not built. Heals by draining monsters, where the Witch heals straight. **It drains life as light, never blood** (ContentRating.md): threads and rain that
glow, nothing wet, nothing left on the floor. The names below are working names.

- **Q: Bat Swarm.** Burst into bats and fly through the crowd in a line, biting everything on the way.
- **E: Life Drain.** Glowing tethers drain up to 5 nearby monsters; the health is shared with nearby teammates.
- **Ult: Night Rain.** The sky turns red and rays of light rain over the map: every monster is marked, every hit on a marked one
  heals whoever landed it, and when it stops **every monster under 30% health bursts at once**. **Bat Swarm has no
  cooldown** during it.

## Ghost (utility: saves the team, then punishes)

Not built.

- **Q: Phase.** Go untouchable and drift through monsters, chilling and slowing what you pass through.
- **E: Haunt.** A scream: monsters in range flee from the players for a few seconds (cheap: they walk up their
  flowfield instead of down it). The panic button.
- **Ult: Witching Hour.** The lights drop, a bell tolls, **every downed teammate gets up**, and the team turns into
  ghosts for 8 s: nobody can be hurt, everyone walks through monsters, and every monster a ghost passes through takes
  heavy damage. **Haunt reaches the whole map** during it.

## Werewolf (pure brawler)

Not built.

- **Q: Lunge.** A leaping claw strike that tears through a line of monsters.
- **E: Howl.** Damage and speed for you and every teammate in earshot.
- **Ult**: not Full Moon (a huge wolf for 10 s), which reads like the Minotaur's Frenzy: the Werewolf gets another
  ultimate (the user's, 2026-12-04).

## Witch (carries the team by healing it)

The team's medic (Survive a Million Monkeys' Medic takes the job, never its names). Numbers in `WitchCore` and
`Data/Abilities/PotionToss`, `Cauldron`, `MidnightRide`; drawn by `Client/Utils/witchFx`, `potionFx`, `cauldronFx`,
`rideFx` (VFX.md 70); models `Assets/models/Abilities/Witch` (Healing Potion Models.md 49, Broom 50, Cauldron 51);
sounds Sounds.md, the Witch class. Uncommon, no passive.

**The broom.** A Witch whose Movement look is Broom Ride (the Witch bundle's; the class itself comes with the Witch
Hat: PlanCosmetics.md section 8) rides her broom all the time (the user's, 2026-12-05: a broom on the back fought the
guns carried there, and riding it is the class's look). **The ride is drawn only**: her body walks, jumps, climbs and
is hit as any other, so no player stands where enemies cannot reach. What the user asked of it (the rules are
Architecture.md's Witch entry and the seated-pose rules): a normal broom, no saddle ("a normal broom is better"); a turn
reads exactly as on foot (a seat locked to the root turned slower and was sent back); her body idles on its own (not
only the broom moving), legs swinging together (out of step they read as a walk); holding nothing, both hands on the
stick; the glass heart hangs as a pendulum; her steps are replaced by the broom's hover loop, never a footstep cue.
Going down throws the broom (it tumbles, clatters and lies there, the user's "we can try an animation"); her next
body calls it back.

**What heals carries a heart** where the weapons carry the skull (the user's): the potion, the broom's charm, the
cauldron's buckle.

- **Q: Potion Toss.** A bottle lobbed on an arc, following its target, that smashes and **heals every player and
  structure in its splash by how near** (all of it where it lands, a little at the edge: the user's, 2026-12-08), and
  **burns the monsters there** as healing burns the undead (the user's). Who it goes to, in order: the teammate under
  the crosshair; the Witch's own feet when she looks down at them ("it should be able to heal herself", 2026-12-08); a
  hurt structure under it; else the monster near the crosshair whose splash burns the most (`AreaAimCore`: "it should
  still throw it in the best spot to kill the most enemies"); else the most hurt teammate; else herself, so a press
  always throws. Two builds sent back: looking only round the aim point threw at the Witch herself; the first body
  along the head's line took the one in front of the aimed one. Empowered (Midnight Ride): free, fast, two bottles,
  and **with nobody hurt in reach both go at the monsters** (healing nobody needs is wasted).
- **E: Cauldron.** Called down where she aims, it falls as a blow, then boils: teammates and structures in its ring
  heal over time, monsters that wander in are boiled and spat out past it. One a Witch. Meant to have health that
  monsters chew (not built: it has none).
- **Ult: Midnight Ride.** The broom climbs and flies a wide loop over the team, steered toward her camera's look and
  flown by her own client; she keeps shooting. **Its first pass heals every player and structure to full** as a wave
  reaches them, however far; her trail of sparks heals what is under her; Potion Toss is empowered meanwhile.

**Heals structures too** (the user's, 2026-12-08, built): both placing classes' structures are alive (the Mandrake's
plants, the Gargoyle's stone creatures), so the Witch is the one who mends them and every builder wants her beside them
(the Mandrake's own mending Q, Bloom, was given up for it). Structures are healed through the leaf
`AbilityService/Structures` (`Statues.Heal`, `Pods.Heal`), never by a kind reaching into DefenseService. Players
first and never wasted still hold: a full structure is passed over as a full teammate is. How a hurt structure shows
is the game's to show, never the model's.

**Not a revive.** Revives are sold and free at a wave's end, and the Ghost's Witching Hour gets everybody up: a potion
never raises a downed teammate, and nothing heals a downed player.

**Open**: the Cauldron's health.

## Mandrake (carries the team by growing a garden)

Called the Bog Monster until 2026-12-09 (the user's: every class but Human is a monster, and none says so in its
name). Its code keeps the old identifiers (`EClassesIds.BogMonster`, `BogCore`, `Models.Bog`). Rare, no passive: the
rank left free below Epic, and a class the team wants should be common in a match (Survive a Million Monkeys' Engineer
is Rare as its Medic is Uncommon). Numbers in `BogCore` and `Data/Abilities/SpitterPod`, `BigBite`, `Overgrowth`;
server leaf `AbilityService/Pods`; drawn by `Client/Utils/podFx`, `biteFx`, `bogFx` (Animations.md 49 and 50, VFX.md
82); sounds Sounds.md, the Mandrake class.

The team's builder: Survive a Million Monkeys' Engineer places as many turrets as he can pay for, and this takes that
job in its own fantasy (a goblin with a Repair hammer and an Overdrive was "too much like the engineer", the user's).
**Reworked 2026-12-08**: Bloom, the Q that mended anybody's placements, is gone; the Witch heals structures instead.
The class wears the Spitter Shoulders (a pod on each shoulder, roots wound down the arms as vines: the user's "vines
around the player arms and spitters as shoulder pads", in place of the plan's moss; Models.md 73). Its bundle's
movement is to be the Toad Ride (not built: PlanCosmetics.md section 8).

- **Q: Big Bite.** Roots burst up under the crowd at the smart aim, hook them and drag them into a knot; a giant pod's
  jaws burst out of the floor round it and snap shut; what dies is swallowed and pulled under, survivors are chewed
  and spat out flying, a swamp pool slows what is left. Picked by the user after "Root Pull" alone (roots that only
  bunched a crowd for others' blows) was "underwhelming": **an ability needs its own payoff, never only a setup.**
  **Good with no pods at all** (the user's); pods in reach bite the knot too, a bonus. A boss is bitten, never dragged
  or swallowed. Accepted clash: the Skull Staff's Death's Head also swallows, but it chomps forward along the aim where
  this drags a ring in and bites up out of the floor. Turned down: a giant thorn tree (too close to Corpse Lance).
- **E: Spitter Pod.** A seed is tossed and a snapping plant bursts out of the floor, spitting thorns at monsters in
  range (ranged: the user's, distance gives the better fantasy). It costs Gold on a short cooldown, so Gold is the
  main limit, with a cap a player ("for it to be wanted"); a ninth withers the oldest. **Aimed at one of your own pods
  it feeds it a level** (4 levels, 4 looks; a kind's `Price`). A pod is a ward of the field: monsters route round it
  and bite it, and a Witch heals it. **A pod turns before it spits** (the user's: a spit went to bodies behind the
  plant): the server waits for its stalk's turn and every client turns it on the same timing.
- **Ult: Overgrowth.** Reworked 2026-12-08 (the user's: "too little of a thing ... like Heimerdinger's ultimate": a
  big turret while still making the others better, the pods changing colour and a little bigger). A **giant pod**
  erupts where aimed, roaring, slams its head down, stands as a ward monsters bite, spits big gold thorns and lobs
  globs of sap from its buds at the thickest crowd, and collapses into the floor at the end. Meanwhile every pod of
  the caster's is mended and **overgrown** (a parked rig of its own, never a Size or glow write), spitting faster and
  harder, and Spitter Pod is free and instant. The giant is one model (Models.md 72; the user's: "bigger and more
  powerful than the others ... only one of this, we will use the head for the bite ability"): its head is Big Bite's
  jaws. A gullet of sap under its chin was "too goofy" and taken off.

Combo with the Witch: she heals the players and his pods; his knot bunches the crowd for her splash and everybody's
(a Boulder, a Grenade Launcher, the Ghost Axe, Shatter).

**Performance rules** (Architecture.md's Mandrake entry has the wiring): a pod is never placed or destroyed by the dozen
(parked and reused as enemy rigs are; an upgrade is one rebuild, fine); no `Size`, `Transparency` or glow write on a
standing pod; only the nearest pods play clips (scaled by the graphics `Scale()`); thorns of a frame are one damage
call an owner and one unreliable `PodsSpat`; thorns and roots go through `fxBudget`. **Open**: a bench of 48 pods
beside 255 bodies; the Mandrake bundle's price and pass (`ShopCore`); the Toad Ride.

**Models** (all built: Spitter Pod Models.md 68, seed 69, roots 70, giant 72, shoulders 73). What was agreed for them
and still binds a new one: the bosses' flat style on the statue's kit (Models.md 57); one skinned mesh on one skeleton
for all levels, a bone only for what moves; triangles printed a model before a picture (a zombie is about 500 and
every placed thing is paid many times); **growing out of the floor with no Size or Transparency write** (the stalk's
rings slide out like a spyglass from a bulb whose bottom half is under the floor, the floor breaking with
`brokenFloor`); a single big object sized once when pooled costs one rebuild, only many at once was the trap.

## Gargoyle (crowd killer through its statues)

The user's pick (2026-12-06) over a Golem raising stone pillars and a Mummy standing up sarcophagi. Epic, so it has a
passive. It places walls of stone and its walls are its damage; it pairs with the Witch (she mends them). Numbers in
`GargoyleCore` and `Data/Abilities/StoneWard`, `Shatter`, `Awakening`; the statues are the leaf
`AbilityService/Statues`, drawn by `Client/Utils/statueFx` over `gargoyleFx` (kit `Effects.GargoyleFx`); statue
Models.md 57, clips Animations.md 44; sounds Sounds.md, the Gargoyle class. It keeps the kit's rules: no turrets
(the Mandrake's), nothing that holds a body (the Foam Cannon's), no leap (Frenzy's).

- **Passive: Stone Heart.** A monster that bites one of your statues, **or you** (the user's, 2026-12-07: "he himself
  is a gargoyle statue too"), has stone chips knocked off into its face and is slowed, seen on every bite. Only a bite
  from close counts: a spit or a warned area from afar breaks no teeth.
- **Q: Stone Ward.** A gargoyle statue drops out of the sky where you aim, lands as a blow that shoves the monsters
  out, and stands as a ward: it blocks the way, monsters chew it, the Witch mends it. With nowhere to stand it still
  lands as the blow and crumbles (a press always acts). **A statue never breaks by itself** (the user's): only bitten
  through, or replaced by a ninth.
- **E: Shatter.** Every statue fires stone shards at the monsters round it, nearest first. **The Gargoyle always
  shatters too, and so does every statue awake** (the user's, 2026-12-08: cast in Awakening it had shattered the
  player alone).
- **Ult: Awakening.** The statues' eyes light, they tear free and swoop onto the thickest crowds, chaining from one to
  the next, and fly home to settle at the end. **Casting it makes every statue whole** (the user's), and **it brings
  its Gargoyle's statues up to 4** by crashing new ones down round them (the user's, 2026-12-08, so it is never weak
  with none out). Stone Ward is free and instant meanwhile.

**8 statues a player** (the user's, 2026-12-06, from an estimate of 32 in a match of four Gargoyles); a ninth crumbles
the oldest, during Awakening too (its free Stone Ward would otherwise put dozens down). The estimate, from the A13
phone captures (`performance/ingame-2026-11-08`): a standing statue is only drawn (no Animator, no Highlight, the 255
cap untouched), about 4 zombies' triangles, so 32 is about +50% on a full crowd's; awake, about 0.02 ms of the A13's
Animator step each, 32 about 0.6 ms. Only the nearest awake statues play clips; the rest swoop as a rigid pose.
**Shadows stay on** (the user's: Low already turns shadows off, so a cut only costs those who asked for the best
graphics). **Open**: a bench of 10, 30 and 60 statues standing and awake beside a crowd.

**The statue's look** (the user's calls): ONE skinned mesh, the same model from landing to destroyed, **no looks of
damage** (built and taken out: "make sure it's the most optimized it can be"); variety is four perched poses of the
one mesh. **A statue's health is its stone's shade** (the user's, 2026-12-08): `statueFx` darkens its
SurfaceAppearance's Color (the one free write, VFX.md 76), lightening again when made whole. Amber is the class's
glow (violet is the Lich's, red the Witch's, green the Mandrake's).

**Flight.** A Gargoyle whose Movement look is Gargoyle Flight (the bundle's; the class comes with stone horns and a tail
and is lent the wings for each cast: PlanCosmetics.md section 8) flies on its worn wings a stud over the floor, drawn
only, the wings never still (the rules are Architecture.md's Gargoyle entry, Models.md 62, Animations.md 46, VFX.md 78).
SHOW / HIDE takes the wings off and the body walks.

## Minotaur (carries the team by moving the crowd; the Minotaur bundle's)

Legendary, with a passive. The bundle's Double Axe is optional: the horns and a ghost axe do the work. Numbers in
`BullRushCore`, `GhostAxeCore`, `FrenzyCore` and `Data/Abilities`; effects VFX.md 66 (kit `MinotaurFx`); sounds
Sounds.md, the Minotaur class. The class wears bull horns and a bull's tail (cosmetics owned with the class; horns
Models.md 43): **one place on the head whatever else is worn there**, overlapping it (the user's, 2026-12-04: a place
fitted to each head piece was too much to keep up). Its bundle's movement is the Stampede (Animations.md 62). **Its
body is 1.12 times an avatar's** (`TClass.BodySize`: the user's "a little bit bigger by default"), so everything a
client hangs on a body reads the root's size (`bodyFit`, Animations.md 34).

- **Passive: Horns.** Monsters you walk into are shouldered aside, so the Minotaur is never boxed in. A shove, no
  damage.
- **Q: Bull Rush.** Head down, a steered charge: **the body faces where it runs, never the crosshair**. Monsters in
  front pile up on the horns and are carried ahead in a growing heap, never passed through (the Werewolf's Lunge and
  the Vampire's Bat Swarm cut a line; this carries it). The charge brakes into its end, never a dead stop; the heap is
  dumped in a clump, hurt more the bigger it was, and the Minotaur roars a shockwave. **Pressed again it dumps at once,
  skidding** (a kind's `Recast`). **Run into a wall and the heap is crushed against it** in a bigger blow (the user's,
  2026-12-05, after Ballarc's Greatshield charge), timed by the caster's client to land just before the body meets the
  wall (Architecture.md's Minotaur entry).
- **E: Ghost Axe.** The ghost of the Double Axe rises over you and grows **in three jumps** (the user's, 2026-12-05:
  never smoothly), a rectangle on the floor ahead jumping with it to show where it lands; it falls flat onto the
  rectangle, so what it covers is what it crushes. A second press brings it down sooner and smaller, or it slams by
  itself a beat after its last jump. It grows on its own, never while a key is held. It lies along your facing, where
  Bull Rush dumps its clump.
- **Ult: Frenzy.** A huge steered leap, growing in the air to about twice the size, landing in a crater (the bosses'
  broken floor) that throws the crowd out. For about 10 s: more health, less damage taken, both abilities free on
  short cooldowns, the heap wider, **the Ghost Axe twice as big and twice as fast**, and **the weapon in a giant's hands
  reaches twice as far** (the user's, 2026-12-05): Frenzy only adds to the caster's Damage and Area passives, which
  every weapon already grows by, never a number of its own on a weapon. The extra health goes at the end, never
  taking the player below 1. **Every client grows the body itself** (`GlobalClient/Utils/bodyScale`): scaled in steps
  on the server, the body never left the floor (CLAUDE.md: the server never scales a moving body).

Combo: Bull Rush packs the crowd into a clump, the Ghost Axe crushes it, and Frenzy's leap lands on the next one.

## Lich (crowd killer through the dead; the Lich bundle's)

Mythic, with a passive. The Eye Book gathers bodies and the Phylactery collects souls, so the Lich's thing is the
corpses. Numbers in `LichCore` and `Data/Abilities`; drawn by `Client/Utils/lichFx` and `doomFx`, `corpseLanceFx`,
`graspFx`, `doomsdayFx`, `doomRayFx`, `bonePileFx` (VFX.md 67); its models are rigs of rigid pieces posed by code
(Animations.md 36), but the giant skeleton (one skinned mesh on clips: Models.md 42, Animations.md 35, 37, 38); hand
Models.md 44, spikes 45, piles 46, Doom skull 47; sounds Sounds.md, the Lich class. Its colour is a cold violet,
shared by every piece of the kit.

**The aura** (the Lich Aura, a cosmetic the Lich bundle gives): violet soul fire and wisps locked to the body (never
trailing), fire off the hands, a dark mist at the feet, a breathing light. The first build's faint wisps were "too
little of an effect"; a circle under the feet was taken off (the user's, 2026-12-05). Particles and light, never a
Highlight.

- **Passive: Doom.** A skull hangs over the toughest monster near the Lich (a boss before anything) and it takes more
  from everybody (a held curse, set, never stacked: `DebuffsService.HoldCurse`). When it dies the skull flies to the
  next. **The marked body dies into a pile of bones**, two if the Grasp killed it (the user's, 2026-12-05).
- **Q: Corpse Lance.** **A ring of bone bursts out of the floor round the Lich** and rolls out, a spike driven up
  through each of the nearest monsters as it reaches them, which are thrown up, shoved out and Stunned for 2 seconds (no
  swing, a tenth of their speed: the time the ring buys is its worth early, Balance.md 15) (the user's, 2026-12-17:
  the Decoy and Bull Rush "feel safe" since they kill a bunch and get you out from the first wave, where Corpse Lance
  had to be built up first; **its own spikes always fire, piles add on top**, and the ring is the panic button). Then
  the volley: spikes of bone burst out of craters, hang over the crowd's heads, then each dives through a body into the
  floor, the Doomed first. Five come out of the floor round the Lich every cast (the first build refused the press
  with nothing near), and two more out of every pile of bones on the field, however far (the user's, 2026-12-17: a far pile's spikes
  hunt round it, the Doomed one first): **where a body merely died is not kept** (the
  user's: those bodies "didn't leave any piles of bones so there is no point on making them raise from there"). Five
  spike looks so a volley is not one spike repeated; the ring's spikes are the Minotaur's painted spikes in bone.
- **E: Grasp of the Grave.** One giant skeletal hand, a single hit with no grip (the user's, 2026-12-04, from
  `https://www.youtube.com/watch?v=TMajNO4CqG0` 0:14 to 0:19): it claws out of the floor ahead, slides upright through
  the crowd breaking the floor, steering to the nearest boss else the crowd worth most, and topples palm first onto
  it; what the palm kills is pulled under on each client and leaves bones. The user's calls, each one a build sent
  back: **it turns while moving, never standing** ("it should change its rotation while moving"); **the slam is one
  motion with the slide** ("the arm goes out moves and lands smoothly, it already starts falling while moving so it
  never stops"; a build stood still, one whipped round on the spot, one raced, stopped and rocked back); **it hurts
  and shoves what it ploughs through** ("the arm does not damage while moving"); **no warning on the floor**. Its
  steering is `LichCore.GraspSteer`, shared with its film. Not the Ghost Axe: the axe falls from above along your
  facing; the hand comes up from the floor and picks its own target.
- **Ult: Doomsday.** Storm clouds roll over; two giant skeletons claw out of the floor either side of the Lich (four,
  one ahead in the ray's way, were "too much", the user's); the Lich fires a wide ray that hurts and **Dooms** a whole
  line; the guards fight for about 10 s and collapse into piles of bones for one last volley; Corpse Lance alone is
  free meanwhile (`TEmpower.Kinds`). The user's calls on the guards: **they hunt on their own once each is up** (they
  "should move freely and go towards the enemies to kill them by themselves"; never sliding along with the Lich while
  rising, never standing still for seconds after rising); **they mind each other** ("so they don't go for the same
  target if not needed and they don't end up inside each other"), and keep out of the burning ray; they finish the
  blow in hand before they die, one after another; drawn solid to everyone (see-through to their caster "looks bad").
  They cannot be hurt but flinch when a warned blow lands on them. The user's calls on the ray
  (`doomRayFx`): **charged, not warned** (no floor zone: its charge of magic circles and a filling ball is its
  warning); bigger ("it should be bigger"); **steered as a heavy thing** ("just like the one of Vel'Koz ... bend a
  little while it is steering"; "changing directions instantly makes it look robotic": `LichCore.RaySteer`, its far
  part following its near part, `RayPoint`); runs level to the first wall and burns walls as the Laser Cannon's beam
  does. **The ultimate's bar holds full until the guards act**, then burns down over their time.

Combo: Doom marks the big one, the Grasp kills a crowd and leaves bones, Corpse Lance turns them into spikes that hunt
the Doomed one, and Doomsday dooms a whole line, guards the Lich and leaves bones for one last volley.

**Open**: a dummy pulled under in the range (it falls as any).

### The Lich's own look: the glide and the bone crown (picked 2026-12-05)

The user: the Lich "feels super underwhelming compared to the witch and minotaur" (a broom; horns and a tail) with only
an aura. **Flying was ruled out** (enemies must reach every player, and flight is the Witch's Midnight Ride); of the
ideas offered (a glide, a floating crown, skeleton hands, a tattered mantle) the user picked **the glide and the
crown**. The aura stays as it is.

**The glide** (the Lich bundle's Glide movement; the crown is the class's own: PlanCosmetics.md section 8):
`BodyPoseController/Glide` (numbers in its `Tune`; Animations.md 40), switched on by the Doom passive's client. A pose
only: same floor, hitbox and speed as anybody, read off the root's own motion. What it must read as: a floating thing,
not a walker. The body floats a little over the floor on a slow bob, tilts into its speed, push and turns on springs
that overshoot and drift back; the legs hang as pendulums in the world's terms and trail; a lift spring takes up
stairs, ledges, hops and landings. Hops and landings are read off the engine's velocity on the frame they happen (a
smoothed one told a landing six frames late). It leaves soul fire at the toes and a wake of wisps (doomFx), no ring,
no flash. Checked by `lune run tools/lune/glide.luau "$PWD" [beat]` and filmed by
`Assets/effects/lich/preview_glide.sh`. **Open**: its sound (a soft hover, its landing, its push off).

**The crown** (the Lich Crown, built 2026-12-06; `Assets/models/Equipment/blocky/make_crown.py`, Models.md 53; moved by
`EquipmentWearController/Crown`, VFX.md 72), from four pictures the user sent, in the equipment kit's pixel: an iron
band between gold lines, a violet stone in each of its four crests, six bone tusks with violet points, and the soul
crystal floating over the front crest. Asked for "the most satisfying and juicier it can be": it floats over the head,
burns at its points, breathes its glow, and answers its Lich (every kill's soul flies into its crystal, a cast hops and
twirls it, the Doom mark nods it, a blow knocks it, Doomsday lifts it blazing). **It rides the root in body space**,
never a chase through the world (which lagged and snapped), never welded to the head (it shook with every clip). Not
drawn in first person. **Open**: anything when its Lich goes down (it only stops burning).

## Slime (crowd killer for a first day; and a small bundle since 2026-12-31: PlanEquipment.md section 6)

The user's pick (2026-12-30), with the Dragon. **Common, about 1,500 Gems**: the class a new player buys in the first session (about
half an hour of play; the Witch's 4,000 takes 1.3 h). Not built; its models are being made (`Assets/models/Abilities/Slime`). Blue
turning to violet, never green (the Mandrake's). About 20 s ahead of the Human to wave 45 (Balance.md 15). No passive (Common).

- **Look**: a wobbly slime with a face sits on the player's head.
- **Q: Slime Ball.** Splits in two each time it hits a monster: 1, 2, 4, 8.
- **E: Bounce Pad.** The pad slaps down under the crowd and flings everyone on it high; **each monster splats where it lands,
  hurting itself and those it lands on** (the user's: the first design only flung them, "kinda bad"). One that lands back on the
  pad goes up again, higher and hurting more, up to 3 times. The pad stays about 6 s and flings what walks onto it. Players jump
  off it to escape; their own landing does no damage (that is the Rex Legs' stomp). A boss is too heavy: it takes the slap and the
  monsters that land on it. 70 a splat at level 1 (Balance.md 15). Damage from a fall is new to the game.
- **Ult: Giant Slime.** Drops from the sky and surges through the crowd swallowing monsters, seen floating inside it; it grows,
  then bursts into little slimes.

## Dragon (Mythic: the prize at level 250, and the Dragon bundle's)

The user's pick (2026-12-30). **Got at level 250** (about 95 days at an hour a day: `economy.luau`'s model taken to day 100) **or in
its bundle, 999 R$**; whoever bought it gets 40,000 Gems at level 250 instead, which is also its worth (`TClass.Price`). Not sold for
Gems; left out of SHAPESHIFTER ("Own every class but the Dragon"). About 20 s ahead of the Lich, no more: play gives the same class Robux does.
Only the class at the end of the road for now, no egg on the way (the user's). Not built; its models are being made
(`Assets/models/Abilities/Dragon`, the worn pieces in `Equipment/blocky/make_dragon_*.py`).

- **Look**: leather wings, a tail that ends in horn blades, a chest that glows with fire. Never to be taken for the Gargoyle.
- **Passive: Wildfire.** A monster that dies in your fire makes the fire spread.
- **Q: Fire Breath.** Swept with the camera while still shooting; the floor stays burning where it passed.
- **E: Fire Tornado** (in place of a wing gust that only pushed). Two wingbeats spin up a tornado of fire that travels through the
  crowd as the Orbital Cannon's beam does (the user's, 2026-12-31: straight at the most monsters, a boss counting for 12), lifting and burning them; it grows with every fire it crosses (so Fire Breath first
  makes it huge) and collapses in an explosion that leaves the floor burning. Strong with no fire on the floor too. It takes the
  idea of the Tornado Fist (PlanWeapons.md), which is dropped.
- **Ult**: the player becomes a full dragon, flies one pass leaving a road of fire, crashes down and fights on with Fire Breath free.
  **The change** (the user's, 2026-12-31: "like Shyvana's ultimate ... damage everything in the way while doing a jump/leap forward and morphing into the dragon"): a crouch, a leap that burns and throws aside all on its way, the dragon out of the
  fire in mid-air (what is worn grows first), straight into the fire pass. **It never slows and never roars** (the user's, the same day), about twice as long as the first film so the change can be seen, and the camera is the player's own on springs. **As the dragon they turn slowly and it is animated, never a slide**: the head at once, then the neck, the feet stepping round, the tail last ("like The Isle's dinosaurs").
  The worn tail is calm, "an intelligent being": no lash.

**The bundle** (2,000 Gems, as the others): the **Dragon Claw** (PlanWeapons.md), its wings' flight and a second movement (the user's, 2026-12-31: "the movement of the wings is not enough for the dragon, the gargoyle already has something like that, it should come with the bundle too"). **Open**: its accessory.

## What it costs to build

- **How a class is added**: each ability is a data file in `Data/Abilities/` (an `EAbilitiesIds` id, a `Kind`, its
  numbers and level steps), a class a file in `Data/Classes/` listing two and an ultimate. An ability that behaves like
  one already built is only a data file; a new behaviour is a new `TAbilityKind`, a module in `AbilityService/Kinds/`
  and one in `AbilityController/Kinds/`, its line in both `KINDS` tables and its family in
  `GlobalClient/Utils/warmAssets`. Nothing in a kind knows its class, so two classes can share one.
- **What the contracts give** (added with the Minotaur): a kind may take the slot's press while its last cast is out
  (`Recast`) and ask for that press itself (`Wants`); a passive that does something is a kind (`TClassPassive.Kind`,
  `Passives/` on both sides); an ultimate that boosts the other abilities writes the leaf `AbilityService/Empower`
  (size, free, a short cooldown, a passive bonus), so no kind reads another; a kind that runs the local body writes
  `AbilityController/Steer` (TimeController is still the one writer of the walk speed). The server carries bodies with
  `EnemyMovementService.Carry` and throws them up with `Toss`.
- **Still to do for a random-ability mode**: `Abilities.State` names the class, not the abilities in each slot, and
  ability levels are saved by class and ability name (`AbilitiesCore.LevelKey`), which assumes one class an ability.
- **Rules every kit keeps**: allies that cannot be hurt (summons, guards, statues) carry no Highlight; a mark on an
  enemy (infected, bleeding, foamed, Doomed) tints its own Highlight or floats over it, never a new Highlight, so the
  255 cap holds; there is no blood (VFX.md 142); every area hit is one `DamageMultiple` a tick,
  never one call an enemy; a match with several of one class caps how many of its big things stand (4 Doomsday
  guards, 8 statues and 8 pods a player).
- **Each new class's order of work** (as the last three went): the models first, with three or more looks side by side
  for the user to pick where the look is open; triangles counted before pictures; rig and clips filmed in ror from
  where a player stands; then the kinds; then a sound round (silent until then); then the balance grid
  (`tools/lune/run.luau ... none <Class>`, Balance.md section 15).
