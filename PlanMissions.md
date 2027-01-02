# Missions on a planet map (plan)

A run gets a goal and an ending: the host picks a **mission** on a 3D planet, the squad drops in, does it, and only then
the pods come to take them home, or they stay for more. Asked for 2026-12-16 ("like in Helldivers 2"; "only give the
option to extract when the player finished its mission"). The screen is filmed as a mock-up, which the user
likes; **what is built is in section 7**.

**The mock-up** (`Assets/ui/missionmap/`, its README first): `preview/pick.mp4` (15.6 s: the screen opens, a mission
picked, Hell, the globe flung by hand, another pick, CREATE) `preview/return.mp4` (9.2 s: back from a mission done) and
`preview/trip.mp4` (30 s: the whole trip, from the pod to the map, friends invited and voting, back to the pods, the clock's two buttons
and the launch).
The globe is the lobby's own in ror, the screen the game's own UI parts in rur.

## 1. The run

1. **Drop in with one goal**, on the HUD from landing to the end (CRYSTALS 0 / 6).
2. **The waves go on as now**, auto-skip included. The mission is done on the map in the middle of them, in stages that
   each come on a later wave. Today's events stay as optional extras between the stages.
3. **The pods come with the boss's fall** and the shop (the user's, 2026-12-24): `RestService`'s rest, EXTRACT at the pod's door, a full
   pod lifts off. The goal done brings none, before him or after (NOW DEFEAT THE BOSS!): the next boss's rest takes
   the prize home (the user's, 2027-01-01; until then one done after him brought a rest of its own, on any wave). His rest comes with the goal undone too (2026-12-20), and going home then leaves
   the mission's prize behind. Until 2026-12-24 the goal done brought pods of its own, before the boss.
4. **Extract or stay.** Staying is today's survival: pods again after each boss, each boss beaten adding its
   `EXTRACT_BONUS_PER_BOSS` (20%).

Rules (the user's, 2026-12-16, after "I see it as a really easy mission, I don't know the difficulty there"):

- **Nobody searches.** The map is crossed in about 12 s (264 studs at 22), so everything of a mission is marked from the
  start. What is hard is what is done while the crowd is on you.
- **A stalemate gets you nowhere** ("what stops the player to just keep one zombie alive"):
  1. progress comes from **kills** wherever it can (FUEL, below), or the thing raises monsters of its own when it is quiet (the crystals, the drill);
  2. what is not killing **brings monsters of its own**, whatever the wave has left, **and they keep coming until it is
     done**, never once ("I will pick it, drop it, kill, pick it again and just go slowly");
  3. the next stage only comes on a later wave.
- **A mission is never failed, only slower.** Nothing of it is lost for good and nothing has a timer. Slow players and kids finish it.
- **No trick to know**: never a rule a player has to be told to get past ("a player that doesn't know the technique gets
  frustrating").
- **Auto-skip is never held back** by a stage (holding it was refused). What monsters bite (the drill, the Gem Drill
  event too) has its health by how many monsters are out, so a swarm brought on by skipping is met by as much health; what
  players break does not, since a swarm already leaves them less time to shoot it.
- **FUEL** is what kills give a mission: a glow of its own that flies in by itself, only in the run. **Never the shards**: players
  save those up for the black market and would think theirs are being spent.
- **Pods after every boss, the mission done or not** (the user's, 2026-12-20, replacing "no pods before the mission is
  done": the stall missing after a boss felt strange). Extracting before it is done keeps the run's Gems and the extract
  bonus and loses the mission's prize; the pod's tip says MISSION NOT DONE first. **Dying keeps what was earned**, a
  boss's pieces too (the user's, 2026-12-21); what is lost is the mission's prize (its roll for Bravo's armor with it) and the
  extract bonus. The tip for staying and the results both say the prize is lost.
- **Survival is no longer a mode of its own**, it is what comes after the mission. Waves count from the first, so the
  wave records and their boards stay as they are.
- **The mission is apart from the events** (the user's, 2026-12-16: "it should be something apart and have the events on top of it"): a Gold
  Zombie, the upgrade pod or a boss comes while a stage stands, as in any run. The events keep their own one-at-a-time rule among
  themselves. Every mission to come is built so: its pieces hold their floor, it has its own place on the HUD, it eases off under a boss.

**How long** (`tools/lune/run.luau`, the average player, Normal): the wave 20 boss comes at about 9:00 solo and 6:40 for
four, and takes about 3:00 and 2:30. The upgrade pod comes at waves 5, 10 and 15. With stages at waves 3, 7 and 12 a
mission is done by about wave 13 (5 minutes solo), and the pods come with the boss's fall, about 12 minutes in (until 2026-12-24 at wave
13, before him: "why the pods come before the boss?").

## 2. The missions

Each asks for something different: shoot targets, hold a spot, fight a boss, hunt marked monsters, carry.

| Mission | HUD | What happens | What keeps it honest |
| --- | --- | --- | --- |
| **Break the crystals** (the easy one) | CRYSTALS 0 / 6 | Two giant crystals fall at waves 3, 7 and 12. Shoot them, in any order. The last one bursts and takes the whole crowd with it | Each raises its own dead for as long as it stands |
| **Guard the drill** | FUEL, SITES 0 / 3 | It lands, massive, and fills while a player stands in its ring, 60 s for all of it (the user's, 2026-12-26: children saw they must be inside, not that they must kill); every kill inside flies into it as FUEL on top. Bitten down it breaks, until somebody has stood in its ring long enough to repair it (no prompt: the user's, 2026-12-16). Filled, it bursts and goes to the next site. As long as it takes | With hardly a monster about it digs some up round it, which pay nothing; a rest's quiet fills nothing |
| **Defeat the T-Rex** | ARMOR 0 / 3, then his bar | Remade in crystal, he ambushes the squad about three times during the waves (nothing stops for him), one crystal attack each time: crack that piece and he is gone. At wave 20 he stays: the armor breaks there, each piece making him faster, then his heart ("The T-Rex's story", below) | He is the danger, and harder than the wreck |
| **Rescue Bravo** (story) | BRAVO 0 / 4 | Four troopers shut in crystal, back to back by the dig's pit where the tutorial's scan found them, marked from the landing. Crystal rounds would hurt them inside: their crystals open only to **the breaker**, made from the drill's samples (chapter 2). Monsters in the waves glow with a piece of the key, its charge; three pieces open one. **The trooper freed stays and fights beside the squad**, so each one makes the waves easier and feels like an upgrade | Keys only come with the waves; nobody is walked anywhere |
| **Launch the rocket** | FUEL CELLS 0 / 3 | Kills fill a cell. Carrying one, slow and with no gun, wakes a pack out of the ground that hunts its carrier, **and another every few seconds until it is loaded**, carried or dropped. Then a countdown with a rush of its own, and it takes off and wipes the map | The packs keep coming |

**Two or three in one run** (the user's, 2026-12-16): a bigger mission is made of these, their stages taking turns on later
waves (Guard the drill + Rescue Bravo; the T-Rex + the crystals + Bravo). The troopers freed in it help with the rest. Bigger pays
more. The pods come once all of it is done.

**A ladder, for everybody** (the user's, 2026-12-24): a mission asks for the one before it **finished**, and then for its level **or its
Robux** (Guard the Drill 49, Rescue Bravo 49, Defeat the T-Rex 99: 197 for all of it). Robux skip the level, never the story: a payer sees
every chapter in one sitting, and skips nothing a free player has to play. Finished is its goal done **and its boss killed** (the
user's: the next opening shows what his ending left), in one run or two, on any difficulty, as a guest too. One out of the game is stepped over. No bundle of them all. In the game since
that day (`MissionsCore.LockOf`, `PriceFor`, `ROBUX`; `tools/lune/story.luau`), its three products made the same day (the user's yes; `tools/shop/create_missions.py`):
each price shows once the lobby is published, Bravo's and the T-Rex's once those missions are on. To watch: `MissionGoalDone`'s `First` by mission, for one nobody gets past.

**Locked by level** (the user's): every mission is on the planet from the start, the ones ahead with the level they open at, so a new
player sees what they are working toward. The levels follow the story (the user's, 2026-12-20): Break the crystals at once, Guard the
drill at level 5, Rescue Bravo at 7 (10 until 2026-12-24), the T-Rex after it (15 for now). A run of about 20 waves is about a level (4% a wave and the
mission's prize), so about four runs to the drill and two or three more to Bravo. **A player who has it can bring anybody they invite**,
whatever their level; a stranger walking onto the pad needs it themselves.

Order to make them: crystals (nearly all of it exists, and it is the fiction's own: the crystals wake the dead), the
drill, Bravo (the story's next chapter since 2026-12-20), the T-Rex, the rocket.

### The story through the missions

Decided 2026-12-18 with the tutorial's story (PlanTutorial.md section 1): the tutorial finds Bravo shut in crystal,
saves nobody, and brings back **a shard of the T-Rex's green armor**, the first crystal anything had broken. Every
mission is then **a chapter of getting them out**, so playing the missions is playing the story.

**The first two chapters are in the Spider Queen's cave since 2026-12-23, with a new reason to go: "The roots", below.**

**Reordered 2026-12-20 (the user's)**: the crystals, the drill, then Bravo; the T-Rex comes after the rescue. The breaker
is made from the drill's samples alone. Each chapter is told three times (`TMission.Story`, `Brief`, `Debrief`): a few
sentences on its page on the planet, a line GOOBER says over the HUD as the run takes it on, and one as it is done that
sets up the next. Every line is voiced (`BravoVoices/round3/ship.py`).

| Chapter | Mission | Level | Page | GOOBER as it starts / as it is done |
| --- | --- | --- | --- | --- |
| 1 | Break the crystals | 1 | "Bullets made from your shard can crack Bravo's crystal, but it grows right back. Something under the dig is feeding it. Go down and break it." | "The crystals down here are feeding Bravo's. Break all six." / "It worked! Bravo's crystal stopped growing back. Now we need a safe way to open it." |
| 2 | Guard the drill | 5 | "Shooting Bravo's crystal open would hurt them. The lab can build a safer way, but it needs purer crystal, so deep that only a giant drill can reach it." | "The drill is on its way. Stay in its ring. That keeps it running." / "Samples secured. With these, the lab can build something stronger." |
| 3 | Rescue Bravo | 7 | "With your samples the lab built the breaker. It opens the big crystals without hurting what is inside. Bravo has waited long enough." | "Kill monsters to charge the breaker. Free them one by one." / "All four are out. Welcome back, Bravo." |
| 4 | Defeat the T-Rex | 15 | "The T-Rex got away with Bravo's crystal. It has built itself a new heart and new armor out of it. Break them and take it down." | "The T-Rex is awake, and it remembers you. Break its armor first." / "Its heart has gone dark. Well done, Commander." |

- **The crystals that cannot be broken still cannot**: the dig's rooted violet ones (the field round Bravo) are the
  meteor's own, as Bravo's are; crystal rounds break the giant crystals that fall in a mission and the meteor shower's,
  and only the breaker opens a rooted one.
- **The rocket has no chapter yet**: it stands as a mission of its own until the story needs it.
- A chapter is locked behind the one before (the ladder, above; until 2026-12-24 its level alone opened it). An invited friend can
  still land in a later one, so each chapter's words read on their own.

#### The roots: which map each mission is on (the user's, 2026-12-22; in the game 2026-12-23, not playtested)

Every mission was on the Fossil Dig. It is this now, because a player who has just
left Bravo shut in crystal at the dig landed there again and found neither crystals nor Bravo, with the T-Rex they had
just shot with the Cannon back as an ordinary boss.

**The fiction.** The meteor's crystal is one hungry thing with roots, going down toward the planet's core to feed. It never talks
and has no plan anybody explains. **Bravo's crystal is fed from below: crystal rounds crack it and it grows right back.** So
the squad goes under the dig to cut off what feeds it. Where a root comes up far away, crystals break out there: that is
why other places have them. The meteor shower's break for good, having just fallen, with no roots. Violet is the plant and
wakes the horde; a boss has a heart of its own colour (the T-Rex green, the Queen red, the Gardener orange: proposed).
Dropped: young crystals under the ground and old ones above (nobody would expect it), and going down only to test the rounds.

| Chapter | Place | Boss | Why the squad goes |
| --- | --- | --- | --- |
| 1. Break the crystals | the cave | Spider Queen | Six giant crystals down there feed everything above. Broken, Bravo's stops growing back |
| 2. Guard the drill | the cave | Spider Queen, out of her shell ("The Queen's story", below) | Shooting Bravo's crystal open would hurt them. The breaker opens it safely, and needs the purest crystal, deeper than anybody can walk |
| 3. Rescue Bravo | the dig, as the tutorial left it | T-Rex, a wreck, who gets away ("The T-Rex's story", below) | It no longer grows back, and the breaker is made |
| 4. Defeat the T-Rex | the dig | T-Rex, remade in crystal | His green heart is his own: cutting the roots did not stop him |
| 5. The third boss | a farm grown over into a jungle, on other land | the Gardener (Pumpkin Head) | A root came up far away, and he grows the crystals on purpose |

- **The cave is on the dig's island and runs under the dig.** The crystals sealed the pit, so the way in is an old mine on the island's
  other side. On the mission map the pins stand in two groups, the mine's (chapters 1 and 2) and the dig's (3 and 4, Bravo's on the pit), with
  the mine's mouth drawn on the ground between its two (`isle.py`'s `SITES` and `MINE`, Data/Missions' `At`; `planet.py`'s `MINE_FROM_FRONT`). On the real planet the island is a speck, and both
  launches fall on nearly the same spot: that is fine. The farm is far off, which is its point.
- **The words, written 2026-12-23** (the lit words in bold), all in `Data/Missions` since the move the same day. Chapter 3 keeps its words. GOOBER's four new lines are voiced and shipped (2026-12-23, `ship.py`'s `ROOTS`),
  found by these exact words: a word changed on the way into the data makes its line silent.

  | Chapter | Goal | Page | GOOBER as it starts | GOOBER as it is done |
  | --- | --- | --- | --- | --- |
  | 1 | "Six of them are feeding Bravo's." | "Bullets made from your shard can crack Bravo's crystal, but it grows right back. Something under the dig is feeding it. Go down and break it." | "The crystals down here are feeding Bravo's. Break **all six**." (Determined) | "It worked! Bravo's crystal stopped growing back. Now we need a **safe way** to open it." (Glad) |
  | 2 | as today | "Shooting Bravo's crystal open would hurt them. The lab can build a safer way, but it needs purer crystal, so deep that only a giant drill can reach it." | as today | as today |
  | 3 | as today | as today | as today | as today |
  | 4 | as today | "The T-Rex got away with Bravo's crystal. It has built itself a new heart and new armor out of it. Break them and take it down." | "The T-Rex is awake, and it remembers you. Break its **armor** first." (Determined) | "Its heart has gone dark. **Well done**, Commander." (Glad) |
- **In the cave the crystals burst out of the floor and walls**: nothing can fall there. The meteor shower is off or changed on it.
- **The bosses trade places with their equipment**: PlanEquipment.md section "The Queen comes first". Both are
  in the game since 2026-12-23 (Balance.md sections 8 and 11).
- **The switch did not wait for Rescue Bravo** (the user's, 2026-12-23), so after the tutorial nobody plays the dig until it or the T-Rex's mission
  is built, and the T-Rex can be met nowhere. What asked for him waits by itself and comes back with him: his page and his guards' on the
  index, BONE TO PICK and EXTINCT (out of 100%'s count), his two orders (`OrdersCore`, never dealt). His set cannot be won.
- `MapsCore.DEFAULT` (nobody's token) is the cave; the tutorial's own map is `MapsCore.TUTORIAL`, the dig.
- Bravo's level is 7 (the user's, 2026-12-24; 10 was about 9 runs away, all in the cave). Proposed, not answered: a violet vein across the
  planet joining the places, lit as the player gets on.

#### The T-Rex's story: broken, escaped, remade (2026-12-23; agreed with the user; in the game and switched on since 2026-12-24: `Assets/models/Bosses/TRex/story/INGAME.md`)

The user's: the tutorial takes from him the crystal that woke him, so in mission 4 he is to feel **remade out of a lot of
crystals, getting back what he lost**; the old T-Rex coming back whole in mission 3 made no sense; and what is left of him at
the end of the tutorial is broken the same way as the new model. The rest was proposed to the user and agreed.

| When | How he looks | How it ends |
| --- | --- | --- |
| Tutorial, up to the beam | today's model | The Cannon breaks him; his eyes catch in the last shot |
| Tutorial from the beam on, and mission 3 (Rescue Bravo) | **the wreck** | Mission 3: beaten, he collapses, takes the crystal left from freeing Bravo and **dives under the sand** |
| Mission 4 (Defeat the T-Rex) | **the crystal T-Rex** | Armor broken, then the heart: **he dies for good** |

**Two models, on today's skeleton and at today's size**, so the clips, attacks and executions carry over and the hit areas
measured from him still hold. The wreck is made first; the crystal one is built on it, so its crystal fills the wreck's own breaks.

1. **The wreck.** Cracked bones, broken spines, a chipped snout, missing teeth, dull green (the heap has that paint already).
   - The biggest break is the **chest**, where the shard the player catches flies out: ribs snapped, the green inside them
     shattered and dark. The new heart grows there.
   - **Both eyes stay, and the sockets and the top of the skull keep their shape**: scene 13 lights both eyes and is measured on
     them (`StationController/EyeFire`; `Skull`'s `FOOT`: he lies on his crown).
   - It is one model in every place: his body from the beam on, the heap his body is swapped for (`TutorialController/Remains`),
     the rig that stands in for the heap in scene 13 (`Skull`, on his Rebuild's first frame) and mission 3's boss and heap in the pit.
   - **He breaks inside the beam's flash** (`rexDown`), pieces and green crystal thrown off, and falls already broken: a broken
     heap alone would change him as he lies on the ground. The heap the tutorial opens on stays whole.
2. **The crystal T-Rex**, all in his own green. More crystals, not smooth plates; his old spines are one neat row, so these are wild and overgrown.
   - **Bones of crystal**, for what the Cannon destroyed: one side of the face, some ribs, one arm, the tail's tip. They never
     break off, so in the last fight he is still not the old T-Rex.
   - **Armor** on the head, the back and the tail: each a thick crust of crystals of many sizes, a few huge and many small,
     growing outward. Each a mesh of its own with three looks: whole, cracked, stumps. Broken, it bursts into loose crystals.
   - **The heart**: dozens of crystals grown into one cluster round a bright core, points out between the ribs. It beats, is
     uncovered as the last piece breaks and goes dark as he dies.

**The fights**
- **Mission 3**: his fight as it is today. Beating him counts as any boss beaten (rewards, chest, pods, the bosses that open a
  difficulty); only the ending changes, from his Death to an escape (`DiveSink` is the start of it). He can come again
  later in the run, since he got away.
- **Mission 4, how he is remade**: broken violet crystals drag to his bones, turn green as they touch him and lock into place. Since 2026-12-24
  that is the MISSION's opening, not his entrance at wave 20: the ambushes show him whole long before it ("The scenes", below).
- **After he dies in mission 4 the next boss is him again** (the user's, 2026-12-24; it was the Spider Queen, which "100% does not have any sense"): his bones go as he comes, his armor whole.
  His two scenes play the first time alone, as every boss's (Architecture.md, StoryScenesService).

**Mission 4's fight (the user's, 2026-12-24, on seeing the models; replaces "break a piece and he runs, its attack gone for good")**. What was wrong: today's
boss with a new skin would be underwhelming, so would losing his own attacks at waves 5 and 10, before the fight they are for, and with a
wave every 25 s or so a stop for each visit is one long pause. Built 2026-12-24 (INGAME.md).

1. **During the waves: ambushes, and nothing stops.** About three before the boss, some 15 s each: he bursts out of the sand while the wave goes on. No
   intro, no bar, no held crowd, no shield. Each shows ONE crystal attack: the tail, then the rain, then the breath. Shooting him (anywhere on him) **cracks**
   that piece (`Armor...Cracked`), which is ARMOR 1 / 3. Not cracked in time he goes under, keeps the damage and comes back a wave later. He loses no
   attack: players learn each alone before they meet all three.
2. **The boss: his armor breaks here** (`Armor...Stump`), in the order they like or tail, back, head (open).

   | Phase | What happens |
   | --- | --- |
   | Armored | Slow and heavy, all three crystal attacks |
   | Each piece broken | A big stagger, free damage; then he is **faster**, and the broken crystals stay stuck in the ground |
   | The heart | He pulls those crystals back out of the ground through the players (warned lines). His heart beats quicker and quicker, each beat a ring to jump |

   Breaking him makes him more dangerous, never less.
3. **He moves unlike the wreck.** Armored: a heavy walk and idle, the club dragged behind him. The heart: hunched, fast, desperate. The bite stays; the charge
   leaves crystal spikes where it ends; the dive comes up in a small burst of crystals (both cut down 2026-12-24: "too much crystal" in his normal attacks). **Gone: the stomp and quake, the bone spines, the four guards.**
4. **He is harder than the wreck** (the user's, 2026-12-24: "make sure this one is harder than the damaged one"). The wreck keeps today's strength and never more. He is harder by what he asks: more
   health in all (armor and heart; proposed 1.4 times the wreck's, about 4 minutes solo against 3), three attacks the wreck has not, shorter rests between moves with each piece gone, and two dangers at once in the last
   phase (a ring and a line). Never by a blow worth a full health bar, nor a warning shorter than a player can answer (PlanBosses.md; the `boss-dodge-target` memory). Measured with `tools/lune/run.luau` and the dodge
   measure before it is played: his kill time and the hits taken by the average player are BOTH over the wreck's.

**His clips, 2026-12-24**: the heavy idle and walk, the tail's swing, the rain and the breath are made and filmed (`Assets/models/Bosses/TRex/story/preview/moves/`), good; the same day all the rest (his entrance and his own death as "The scenes" below have them, ambush in and out, a stagger for each piece of armor, the pull, the bare heart's idle and walk, heavy turns) made and filmed, not judged yet. **Missions 3 and 4's six scenes are filmed the same day on the real dig, camera, light and effects; the user's word given, their sounds picked and in the bank (`Assets/sounds/Review/TRexStory/`)**: `Assets/cinematics/trex_story/README.md`. What each is, its beats: STATUS.md in `story/`.

**What it takes**: about 10 new clips (heavy Walk and Idle, the tail's swing, the rain, the breath, a stagger, the crystals pulled back with the heartbeat, a fast
Walk, his entrance, the ambush's way in and out), their effects and sounds, the fight's code. **First: the tail's swing, the rain, the breath and the
heavy walk**, filmed and shown before anything is wired. The clips are made on the crystal model with its armor on (`Assets/models/Bosses/TRex/story/`): mane, back and
club must not cross where today's clips never took them.

**The words**: GOOBER's two voiced lines of chapter 4 stay as they are. Its page says where his crystal came from (proposed):
"The T-Rex got away with Bravo's crystal. It has built itself a new heart and new armor out of it. Break them and take it
down." (Shortened 2026-12-24 to stay at the other pages' size.)

**Built 2026-12-24, both missions switched on the same day** (`mission trex`; Architecture.md, MissionsService): the mission is done as he dies, whatever is cracked, so ARMOR 0 / 3 is progress and never the end; an ambush
waits for an event, the pod and a boss, and they for it; the page's words above are in `Data/Missions/TRex`.

**It needs chapters 1 and 2 moved to the cave first**: until then the old T-Rex is their boss, on the dig, right after the Cannon broke him.

#### The Queen's story: she sheds her shell (2026-12-24, the user asked for her own as the T-Rex has; the red Queen's model made and passed, not uploaded)

Never crystal grown on her, which is the T-Rex's. **She does what spiders do: she sheds.** The red light in her bones was the real Queen all
along: mission 1 is fought against her shell, mission 2 against what was in it.

| When | How she looks | How it ends |
| --- | --- | --- |
| Mission 1 (Break the crystals) | **the bone Queen**, today's model | Beaten, she climbs her last thread and hangs still; her back cracks and red shines out |
| Mission 2 (Guard the drill) | **the red Queen**: red body, steel blades, scraps of her old bone still on her, her eggs on her back | **She dies for good** (the user's, 2026-12-24, on the film in which she fell and lived: "it survives?"): she flees up her great web, her eggs burst, and it comes down with her |

- **Both stories end in a death that rewards**: the red Queen's in mission 2, the crystal T-Rex's in mission 4. If the run goes on they come back all the same, with no scene.
- **Each mission has one version of its boss**, a second one in the same run too: a mission starts over each time it is played, and nobody minds
  (the user's).
- **Her shell hangs from the cave's roof all through mission 2**, split open: it tells the story to who left mission 1 before its boss.
- **In the game since 2026-12-24** (`Assets/cinematics/queen_story/INGAME.md`): both missions have her as their boss, the red one with a fight of her own since that evening (PlanBosses.md, "The Red Queen's own fight", which replaces the three moves and the 4,000 health proposed below), their six scenes and the shell.
- **What it takes**: one new model (the red Queen, on today's rig and at today's size, so her clips carry over), the shell with no light in it
  (whole, cracked, split, smashed), about 8 clips and the scenes'. The red Queen's first round is `Assets/models/Bosses/Spider/story/`
  (`STATUS.md`): body and eggs, two meshes; the ground warnings are pink and violet, so a red body does not hide them. She must not look like the black market's Queen, who stays somebody else.
- **Proposed, not answered, her fight**: the blades and the Web Storm stay, and three moves come. *The swing*: across the arena on her thread, blades
  out, down a warned lane and back. *The pull*: webs left on the floor drag whoever stands in them to her. *Her young ride on her back* and jump
  off at the squad, in place of the four egg sacs. About 4,000 base health, between the bone Queen's 3,300 and the wreck's 4,850. None of her moves may
  need a roof (mission 4 is in the open).
- **Proposed, not answered, before the boss**: at each of the drill's sites silk comes down from the dark roof and wraps the drill, which stops until the silk is
  shot off. Only the silk is seen, never her.

#### Rescue Bravo, decided (the user's, 2026-12-24): how it plays, and the breaker

- **How a run goes**: all four shut in from the landing. At waves 3, 6, 9 and 12 three monsters come glowing; each one killed sends its piece of the
  key flying to the breaker by itself, nothing to pick up. Three pieces, and the breaker starts on one crystal: **the crystals get angry and raise the dead until
  it is open** (without that rush the mission was only 12 marked monsters). All four out, the pods.
- **Each crystal is angrier than the last** (the user's yes, 2026-12-24, to "should it be harder?"; `breakerTune.ANGER`): alone, 4, 6, 8, then 10 of the dead every 1.9 s, at most 16, 24, 34 and 45 of them standing, half as many again an extra player. Doc's
  crystal answers the ray's second strike, and Kane's the last two, with a **Stone Colossus** out of the sand on the squad's side. Doc's stays when the crystal bursts, for the squad and Doc to finish; Kane's burst takes everything, the second giant still half out of the floor. Not
  defending the breaker: that is Guard the Drill. An opening still cannot fail and lasts 14.4 s. Numbers to be tuned on a real run.
- **A trooper freed follows the squad** and fights for the rest of the run (never holding the pit). **Monsters ignore them**: they cannot be hurt.
  Each does about **10% of the squad's damage**, its kills' Gold shared by the squad.
- **Level 7** (10 before): 10 was about nine runs in the cave first.
- **The breaker is a giant tuning fork** (`Assets/models/Missions/Breaker/breaker.py`, round 1 made 2026-12-24, passed; Models.md 139): a crystal
  rung at its own note comes apart and the trooper in it feels nothing. The key is one long crystal in three pieces, put together in the air between the prongs,
  so how much of it is there is how far along the squad is. Whole, the fork tips at Bravo's crystal and a hammer strikes its heel, **once a piece: crack, crack,
  open**. Its base holds four small samples, lit one a trooper freed. 30 studs tall, so it is also the place's mark from afar.
- **It stands back and fires a ray** (the user's, 2026-12-24: "I like it more if its a little far away, mostly to make its ray really good"): 64 studs from the
  crystals, exactly where the tutorial leaves them, west of the pit (the user's, 2026-12-24): `breakerTune.SITES`. That sand was also the trader's stall's and the T-Rex scenes' stage: through the whole
  mission the stall and its pods come down 36 studs west and 68 north of their place (`StoryScenesCore.ShopBy`, `arenaMap.MoveStall`: clear of the crystals and of what his scenes leave there; the Mythic Chest without its shaft), and his three scenes play at -114, 0 (`StoryScenesCore.BRAVO_STAGES`).
- **Built** (2026-12-24, switched on the same day by the user): Architecture.md, MissionsService; its effects VFX.md 131. Checked by `tools/lune/bravomission.luau`,
  filmed in ror (`Assets/effects/breaker`), played alone in Studio by the console with no script error. Round 2 of the ray the same day (the user's: "more buildup", "juicier"): an opening is 14.4 s, a charge before each strike. An opening's sounds are its own since 2026-12-24 (`Assets/sounds/Review/Breaker`); its fall, landing, legs and the pieces locking in still borrow the drill's and the pods' (`breakerShow`'s
  CUES). Not yet: a squad, a phone, a whole run by play, the balance with four helpers.
- **No outlines on the four** (the user's, 2026-12-24: "I don't think is needed"): they come half out of their crystals instead, as in the tutorial, which has the same crystals (`TutorialCore.BravoCrystals`).
- **Open**: The carriers' mark on the screen is a bolt: no picture of the key's piece has been made.

#### The scenes: each mission's opening, its boss's entrance and ending (agreed 2026-12-24; missions 3 and 4 filmed the same day, liked after round 3, `Assets/cinematics/trex_story/`, in the game and played in Studio the same day; missions 1 and 2, the Queen's, filmed 2026-12-24, sent, not judged: `Assets/cinematics/queen_story/README.md`)

The user's: a scene as the mission STARTS too, to make players wonder what comes and play the whole run to the boss, never too revealing; and a boss's
ending goes on in the next mission's opening.

| Mission | Its opening, as the squad lands | The boss's entrance | The boss's ending |
| --- | --- | --- | --- |
| 1. Break the crystals | 5 s. The pods drill in. Silk hangs across the dark cave, one thread trembles, and a steel blade slowly pulls back out of the light | 12 s, today's: down her thread, the blades sharpened, the screech | 7 s. Her legs give way. She drags herself up her last thread and hangs still, her red light gone: it looks over. Then a crack runs down her back and red shines through |
| 2. Guard the drill | 5 s. The same crack, close: it splits open and she is empty. Back to the whole shell hanging as the pods land under it | 10 s. The shell shakes, falls and smashes before the squad. Silence. Long red legs come down out of the dark one at a time, she lands on her old bones, her young climb onto her back, she screeches | About 17 s. She flees up onto her great web. Her eggs burst one by one, rays out of her, all of it is drawn back in, and she bursts: the web comes down with her, her legs draw in, her eyes go out, the cave's light comes back: a word (EXTERMINATED, proposed) |
| 3. Rescue Bravo | 10.6 s. Where he fell in the tutorial: no bones, their marks in the sand and a trail; his tail slides down a hole. The squad's pods land round it and he bolts away from them, deep under the pit: he is broken, and hiding. Out of his trail climb the dead, the first wave | 12 s. The broken end of his tail circles the squad. He bursts out broken (one arm, an empty chest), stumbles, gets up and roars, and the roar cracks; his eyes light in the dark: **BROKEN T-REX** | 9 s. He falls into a heap. By his skull lies a crystal left from freeing Bravo: his eye lights, he bites it, it pulls his bones back into line, and he dives through the floor. The chip he left turns green |
| 4. Defeat the T-Rex | 19 s (remade 2026-12-26). The crystals he lost wake on the sand and are dragged down his hole; the lens falls after the greatest of them, down the shaft to him. His skull with that crystal in its teeth: it turns green from his teeth out; those that fell lock on, violet, faster and faster. His heart beats twice and the green runs through all of him. He roars at the lens and bites it off, draws the air in, and THE ROAR throws the lens up the shaft into the day. The squad's pods land round the hole, he roars again under it, the floor jumps four times, ten mummies climb out and the hole falls shut: they are the first wave | 18 s. The ground beats like a heart. He tears his way out with his armor cracked, comes at the squad, finds them with one eye, smashes the ground with his tail so that crystals rise all round him. He sinks low, everything dark but his heart, and roars at the sky; he bites down and stands there heaving: **CRYSTAL T-REX** | 14 s. His heart beats too fast and cannot be held: rays break out of it, everything is drawn in, and it bursts, all his crystal off him. The green goes dark from his tail to his head, he takes one more step and falls apart into plain bones. Last, his eye goes out: the one that lit up at the tutorial's end. The day comes back over the dig: **EXTINCT** |

- **An opening never promises what the next waves do not bring** (the user's, 2026-12-24: "nothing happens after it goes straight at them because they need to go through like 15-20 waves first"): it ends on what does come next.
- **Mission 4's day ends as he draws near** (the user's, 2026-12-24): a sunny landing, the sun going down as the way to him fills, through a red evening, to his scenes' own sky while he is
  up, and the sun out again with his death, as in its film (`Client/Utils/missionDusk`). **Rescue Bravo's goes down with its bar too** (the same day): dark as the Broken one comes, a red evening
  once he has got away, dark again on the way to the next (`TMission.Sunset`).
- **Their names** (the user's, 2026-12-24): **Broken T-Rex** (mission 3) and **Crystal T-Rex** (mission 4); under them, proposed, THE FALLEN TYRANT and THE TYRANT REBORN. Shown on the entrance's card and the boss bar.
- **Round 4 of her films** (2026-12-24, `Assets/cinematics/queen_story/ROUND4.md`; sent, not judged; 17, 21, 15, 20, 21 and 20 s): she has a DEN, a black hole in the roof over her great web (Maps.md 21), and is in it between scenes; her blades are no longer sharpened; both roars have effects; both jumps have a push. In mission 2 the shell hangs in the map from the opening until her entrance.
- **Round 5 of her films** (2026-12-24, `Assets/cinematics/queen_story/ROUND5.md`; passed, all six in the Game place, mission 1's scream since then ONE): every roar comes out of her MOUTH (VFX.md 132), no rays off her; eyes swell alight and die down, never a snap; in mission 1 she climbs back up on her legs and jumps from the web without a pose; in mission 2 she turns round while the lens is away, comes down while her legs are planted, and the shell has lost the half of its face that she wears.
- **Round 3 of her films** (2026-12-24, `Assets/cinematics/queen_story/ROUND3.md` has the user's notes; sent, not judged; 14, 19, 15, 15, 21 and 19 s): the cave gets her webs in the Web of Fortune's style (Maps.md 21), she stands on her great web in the openings and in mission 1's entrance, and mission 2's opening shows her climbing off it instead of in a flash.
- **What the Queen's films changed in the table** (2026-12-24, round 2): both her openings end on the first wave climbing out, not on her (the user's note on the T-Rex's: "and then what happens? nothing"): in mission 1 her taps on the thread call them, in mission 2 a piece of the shell she shakes loose falls among the pods. Lengths 13, 17, 15, 13, 20 and 16 s.
  Mission 1's ending cuts into mission 2's opening on one frame. Her second name on the card is proposed: RED QUEEN, OUT OF HER SHELL.
- **An opening never shows the boss whole, nor says a name**, and GOOBER does not explain it: his line stays the mission's. The T-Rex's shows the
  most because he changes the most (the user's): it has to be plain that this is him. His first ambush is where he is seen whole.
- **An opening stands by itself**: the mission is done by about wave 13 and the boss comes near 20, so many players never saw the ending before it.
- **When they play**: an opening on every run of its mission, replays too (the user, 2026-12-26), skipped as every scene is, by the whole squad holding. An ending every time, between the boss falling and the pods, skipped as an entrance is, by the whole squad holding.
- **As the mission's goal is done, one sign of the boss and no scene** (proposed; no pods come then since 2026-12-24): the cave shakes and the silk trembles, or something passes
  under the sand. Going home then is going home without knowing.
- **The bone Queen's Death clip goes** in mission 1: she has to stay whole to hang there. Its start (the legs giving way) is kept.
- **Order**: the red Queen's model, then the bone Queen's ending and the drill's opening as one film, shown before the T-Rex's.

**A map with three missions plays as three maps**, which is the point for a team of one. A mission is a map and a goal;
only `Baseplate` is in `MapsCore.LIST` today, so every pin leads there until the dig is built.

## 3. The map screen

In place of CREATE PARTY's MODE and MAP. Difficulty, party size, access and CREATE stay as they are.

- **The dig is one place, drawn at two sizes** (the user's, 2026-12-22): the real planet (every tutorial scene, the one under the station,
  where a launch falls: `MapsCore`'s `At`) has a tiny island alone in the ocean; the mission map's own ground and sky (`MissionLight`'s
  `MapGlobe` and `MapClouds`) draw it big enough for its missions, for at that size it was a continent in the scenes.
  `Assets/models/Lobby/Planet/isle.py` holds every place and size (Data/Missions' `At`, `MapsCore`'s `At`, `StationController/Planet.DIG`:
  change them together); the crystals' light keeps off both. The scenes aim by the map
  itself (`StationController/Planet.Topped`): the pod falls to where it lands, the ray to where the T-Rex stands, the climb is from where
  the pod stood. The pictures go into a place with `tools/lobby/put_isle.py lobby|afk|game` (after `planet.py`, `spread.py`, `shells.py`,
  `game_art.py` and their uploads).
- **The globe is the screen's left half**, the lobby's own planet, turned by hand (a drag, flung, with its own weight;
  it settles on the nearest mission). The right half is the picked mission: its picture standing out over the panel's
  top, its name, where, the goal in one line, the prizes.
- **The picture, name and prizes answer the pick together**: the globe turns the place to the front, the page slides, the
  prizes roll to their new numbers.
- **A pin** is a plaque with the mission's picture on a stem from its place. Picked, it grows into its colour, its
  brackets close and a light stands off the planet. **One gone round the back waits on the globe's rim with an arrow
  over the edge**, so every mission is always there to press: nobody hunts for one.
- **One is picked as the screen opens** (the story's, or the newest), so CREATE works at once. The screen closes on a
  timer and a new player must never have to understand a globe to play.
- **The harder the difficulty, the further gone the planet.** Picking Hell brings meteors down all over it, the
  crystals' light runs out from each, the rim and the panel go red and the prizes triple. It is the difficulty seen,
  not read. Each difficulty's card says what it pays (PRIZES x3) rather than the best wave.
- **It is one trip that starts and ends at the pods** (asked for 2026-12-16: "we are losing the pods view with the players on the
  pods"; film `Assets/ui/missionmap/preview/trip.mp4`). On the pad the host is sat in a pod, as today; the view is cut in
  the dark to the planet, which is the map (flown through the floor, as the film has it, it moved strangely in the game: the user's,
  2026-12-16). **CREATE locks on the mission** (four corners fly in from far out onto its badge's outline, it takes the hit and goes with them before the dark is full) and the view is cut back to the four pods: today's queue, whole, with the black bodies and slots that open INVITE, the countdown and
  FRIEND BOOST. Its map card is the mission's card (picture, goal, difficulty, prizes). EXIT stays put through all of it.
- **A player sits down exactly as the black body sat** (the user's, 2026-12-16). In the game a body's pose is its place's
  (`Party/Ghosts`' `POSES`) and a player's is drawn at random (`LobbyService`'s `sit`): one table by place in `PadsCore`, read by
  both. No two alike still holds, as the places differ.
- **The launch falls at the picked place**: out of sight under the floor the planet is turned to bring it under the pods, lit. The
  ride's camera changes for it (`DropBayController`: today it looks level at the pods until the white and never shows the planet): the
  pods fall past it, it turns down after them, the white comes about 0.75 s later (`PadsCore.LAUNCH_SECONDS` 3.2 -> about 4).
- **Back from a mission done** the globe comes alone first: CLEARED is stamped on its pin, the light goes out round it
  and the ground is green again, then a meteor falls and the next mission stands up out of it, NEW; the screen comes in
  on that one. The player always leaves with something healed and something new.

### Choosing with friends

The user's (2026-12-16): INVITE on the map, the friends choose where to go with the host, **they vote and the host picks**.

- **INVITE on the map**, beside the party's four seats, under the globe and level with EXIT (a free seat's + opens it too). Who accepts is sat in their pod and sent down to the same map.
- **Only invited players come in while the host picks.** A stranger walking onto the pad still waits for CREATE, so nobody lands
  in a run meant to be solo or for friends.
- **A vote is a press on a pin**: the voter's head flies from their seat onto it, one a player, and hops over when they
  press another. The host sees the heads on the
  pins; everybody's on one pin turn gold. No count decides anything: **the host's pick is the mission**, and it is marked on everybody's map.
- A friend turns their own globe. Their panel is the same, its difficulty and party tiles showing the host's and not pressed; where the
  host has CREATE they read that the host is choosing.
- **The time left** (`CHOOSE_SECONDS`, 30) starts over as a friend comes in, 90 s at most in all.
- What opens a mission is the host's own story and level, or their Robux: whoever they invite comes along (section 2).
- If the host leaves while choosing, the next member is the host and the map stays up.
- Server: joining by invite during `Choosing`, a vote a member (the mission's id, checked against what is offered) sent to the party.

### The countdown's two buttons

The user's (2026-12-16): "a single 'add' would be good and a 'start now' too if the player has more than 3 seconds". Either side of the
queue's clock, **the host's alone** (the server checks it is the host's pad and that it is open):

- **+15s**, once a party: what it adds flies into the clock and the button goes. **A party that fills does not cut short the time its host
  added** (`shortenIfFull` drops it to 3 s otherwise): they start it themselves. It can be pressed in the last 3 s of a full party too.
- **START NOW**, shown while more than 3 s are left: the pods launch on the press. It dropped the clock to 3 s until 2026-12-25; a player
  reported it as a button that did nothing.
- The clock's bar runs over the time there is now, not always over 15 s.

**What is offered**: three missions and the story's, the same for everybody, changing every two hours, worked out from the clock
on every side and never sent (as `BlackMarketCore`'s stock). **No shared war for the planet** (every player's missions
adding to one bar) for now: with few players it stands still and the game looks empty. It can be added on top later.

## 4. What it pays

**The mock-up's prizes are made up** (+900 Gems on Hell); they show the gesture, not the numbers. To hold to: a run
cleared to wave 20 pays 194 Gems today and an hour of waves about 860 (Balance.md section 13).

- Proposed: a mission pays about 100 Gems on Normal as its pods lift off with the player (paid by extracting or by
  staying and extracting later, never to a squad that falls), x1.5, x2 and x3 for the harder ones.
- Then the waves' own pay comes down by what missions add, so an hour still pays about what it does, and a run that does
  its mission pays more than one that does not. `run.luau` first, then the numbers.
- Shards by the mission's monsters (`TEnemy.Shard`).

**Hard, Nightmare and Hell** open on bosses killed (the user's, 2026-12-16; `MapsCore.UNLOCK_BOSSES`): the first on Normal, the
second on Hard, the second on Nightmare. It was wave 50 on the one before, and the plan had proposed three missions.

## 5. What it changes elsewhere

- **The daily and weekly MISSIONS are ORDERS** (the user's, 2026-12-17; done): the lobby's card, the screen, the
  match's notice and the admin panel; in code too (`OrdersCore`, `TProfile.Orders`, `ESystems.Orders`).
- **PlanTutorial.md** put the planet map "for much later": it is this plan now. Its section 3b is this plan's Rescue
  Bravo, changed on 2026-12-16 (the troopers stay and fight instead of being sent home one by one) and on 2026-12-18
  (nobody is saved in the tutorial; the missions are the chapters of getting them out, section 2).
- The map's unlock (a level and boss kills, the path under the showcase) becomes a place lighting up on the globe: the
  padlock on its pin, its unlock played there.

## 6. How it is built

**Server.** A mission is a family of kinds under one system: `MissionsService` with `Kinds` (`Crystals`, `Drill`, `Boss`,
`Rescue`), each answering the events' kind of contract (`Step`, `Clear`, `PlayerLeft`, plus its stages), and
`Data/Missions` for names, places, pictures, stage waves and pay. It asks `EventsService` for the slot so the one thing at
a time rule stays in one place. `MissionsCore` (global) works out the offer from the clock and what opens what.
`RoundService` owes a rest when a mission says it is done, as it does for a boss (`setRestOwed`), and after every boss
whether it is done or not (2026-12-20; until then only once it was). The pad's token carries the mission (`TJoinData.TMessage`), checked again by the lobby's server on CREATE.

**The globe.** A copy of the planet of the client's own, a tenth of its size, away from the lobby, under a camera of its
own with the UI over it: a world view, never a ViewportFrame. The lobby's planet cannot be turned under the station.
What the mock-up taught:

- **Its picture is painted for a planet seen from one side**: it pinches at the poles on the horizon, and a place near one
  shows stripes as the lens goes down. This globe wants its picture without poles (a cube's six faces rounded).
- **The light is shells over the globe.** The mock-up stacks up to 28 of 9,000 triangles each, far too many for a phone.
  In the game: one shell a difficulty with its whole picture (one drawn at rest, two while they cross), and a small
  curved patch a place, on a globe of about 2,000 triangles.
- A heavier difficulty darkens the ground through `SurfaceAppearance.Color`, which costs nothing to write.
- **To try in Studio first**: the mock-up's light is a SurfaceAppearance on Neon, and the game may draw that without the glow.

**The pins** are UI, projected after the camera (`Camera.Value + 2`), in a ScreenGui of their own written only while the globe moves. At
rest nothing moves the globe, so they cost nothing; the clouds and a meteor now and then are its life. Two badges never
stand closer than a thumb, and one pushed aside slides, never jumps (`art/plan.py`'s `badges` is the rule, worked out).

**Hands.** Mouse and touch: drag the globe, press a pin. Pad: LB and RB step the missions, the right stick turns the
globe, A on CREATE. On a phone the party tiles are 34 points tall and CREATE 38; a pin is drawn 32 and pressed on 44.

## 7. Build order

**Built 2026-12-16**: step 1 (Break the Crystals on Baseplate, its plate on the HUD, the pods only once it is done), its prize (100 Gems since the balance pass of the same day, first 40
and 20% of a level on Normal: 100 would have doubled an hour's pay, `run.luau`), and step 3's **map in the lobby**: the trip there and back,
the planet turned by hand, a mission's page, friends invited and voting, +15s and START NOW, the poses by place, the launch falling at the
picked place (Architecture.md, "The mission map"). **Guard the Drill** the same day (Architecture.md, MissionsService): its own model, its
ring, its plate on the HUD, the Gem Drill event kept out of its runs; filmed and run headless, **not playtested, its model still to go
into the Game place** (`put_mega.py`), its sounds stand-ins. Defeat the T-Rex and Rescue Bravo stand on the planet locked, COMING SOON. The user plays the pods at every 20 waves after the mission for now. Not yet: the giant crystal's own model and sounds, the
map's own sounds, the return (step 4), analytics of what is picked, the offer changing every two hours (it needs more than one
mission), a globe picture without poles.

| | What | Why then |
| --- | --- | --- |
| 1 | Break the crystals on Baseplate, the HUD's goal, pods only once it is done, its console commands | If doing a mission and choosing to leave is not fun, the planet does not save it |
| 2 | Its pay, the waves' pay, the difficulties' unlock, through `run.luau` | Before anybody earns it |
| 3 | The map screen with two missions (crystals, the drill) | Two is the least a choice needs |
| 4 | The return: CLEARED, the place healed, the new one | The reason to come back |
| 5 | Bravo's mission with the dig, then the T-Rex's (his wreck, then his crystal model: section 2, "The T-Rex's story"; the red Queen and the scenes beside it) | Content on a thing that works |

Analytics from the first: mission picked, each stage done, done, extracted or stayed, and where squads fall.

## 8. Open decisions

1. **The screen's look**, from the films.
2. **The daily missions' new name**: decided, ORDERS (section 5).
3. **What opens a harder difficulty**: decided, bosses (section 4).
4. **How often the pods come once the mission is done**: every 20 waves, after each boss (the user's, 2026-12-16: "leave it to 20 waves
   right now").
5. **The sounds**: the films use the game's own files as stand-ins; a listening round before any is wired (Sounds.md 8).
