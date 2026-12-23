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
3. **The mission done, the pods come**: today's rest (`RestService`, 45 s, EXTRACT at the pod's door, a full pod lifts
   off), opened by the mission as by a boss. A boss's rest comes too while it is not done (the user's, 2026-12-20), and
   going home then leaves the mission's prize behind.
4. **Extract or stay.** Staying is today's survival: pods again after each boss, each boss beaten adding its
   `EXTRACT_BONUS_PER_BOSS` (20%).

Rules (the user's, 2026-12-16, after "I see it as a really easy mission, I don't know the difficulty there"):

- **Nobody searches.** The map is crossed in about 12 s (264 studs at 22), so everything of a mission is marked from the
  start. What is hard is what is done while the crowd is on you.
- **A stalemate gets you nowhere** ("what stops the player to just keep one zombie alive"):
  1. progress comes from **kills** wherever it can (FUEL, below);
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
mission is done by about wave 13 (5 minutes solo) and **the first choice is whether to leave before the boss**, which the
game has never asked.

## 2. The missions

Each asks for something different: shoot targets, hold a spot, fight a boss, hunt marked monsters, carry.

| Mission | HUD | What happens | What keeps it honest |
| --- | --- | --- | --- |
| **Break the crystals** (the easy one) | CRYSTALS 0 / 6 | Two giant crystals fall at waves 3, 7 and 12. Shoot them, in any order. The last one bursts and takes the whole crowd with it | Each raises its own dead for as long as it stands |
| **Guard the drill** | FUEL, SITES 0 / 3 | It lands, massive, and needs FUEL: every kill inside its ring flies into it. Bitten down it breaks, until somebody has stood in its ring long enough to repair it (no prompt: the user's, 2026-12-16). Filled, it bursts and goes to the next site. As long as it takes | It only runs on kills |
| **Kill the T-Rex** | ARMOR 0 / 3, then his bar | Stronger than the normal one, in the green crystal armor grown back since the tutorial's Cannon broke it, he attacks at about waves 4, 9 and 14: break a piece and he runs. At wave 20 he stays. **Each piece is an attack of his, and broken it is gone for good**: the head a crystal breath swept over the floor, the back crystals raining on marked spots, the tail a swing that throws them | He is the danger |
| **Rescue Bravo** (story) | BRAVO 0 / 4 | Four troopers shut in crystal, back to back by the dig's pit where the tutorial's scan found them, marked from the landing. Crystal rounds would hurt them inside: their crystals open only to **the breaker**, made from the drill's samples (chapter 2). Monsters in the waves glow with a piece of the key, its charge; three pieces open one. **The trooper freed stays and fights beside the squad**, so each one makes the waves easier and feels like an upgrade | Keys only come with the waves; nobody is walked anywhere |
| **Launch the rocket** | FUEL CELLS 0 / 3 | Kills fill a cell. Carrying one, slow and with no gun, wakes a pack out of the ground that hunts its carrier, **and another every few seconds until it is loaded**, carried or dropped. Then a countdown with a rush of its own, and it takes off and wipes the map | The packs keep coming |

**Two or three in one run** (the user's, 2026-12-16): a bigger mission is made of these, their stages taking turns on later
waves (Guard the drill + Rescue Bravo; the T-Rex + the crystals + Bravo). The troopers freed in it help with the rest. Bigger pays
more. The pods come once all of it is done.

**Locked by level** (the user's): every mission is on the planet from the start, the ones ahead with the level they open at, so a new
player sees what they are working toward. The levels follow the story (the user's, 2026-12-20): Break the crystals at once, Guard the
drill at level 5, Rescue Bravo at 10, the T-Rex after it (15 for now). A run of about 20 waves is about a level (4% a wave and the
mission's prize), so about four runs to the drill and five more to Bravo. **A player who has it can bring anybody they invite**,
whatever their level; a stranger walking onto the pad needs it themselves.

Order to make them: crystals (nearly all of it exists, and it is the fiction's own: the crystals wake the dead), the
drill, Bravo (the story's next chapter since 2026-12-20), the T-Rex, the rocket.

### The story through the missions

Decided 2026-12-18 with the tutorial's story (PlanTutorial.md section 1): the tutorial finds Bravo shut in crystal,
saves nobody, and brings back **a shard of the T-Rex's green armor**, the first crystal anything had broken. Every
mission is then **a chapter of getting them out**, so playing the missions is playing the story.

**The first two chapters move to the Spider Queen's cave, with a new reason to go (2026-12-22): "The roots", below.**

**Reordered 2026-12-20 (the user's)**: the crystals, the drill, then Bravo; the T-Rex comes after the rescue. The breaker
is made from the drill's samples alone. Each chapter is told three times (`TMission.Story`, `Brief`, `Debrief`): a few
sentences on its page on the planet, a line GOOBER says over the HUD as the run takes it on, and one as it is done that
sets up the next. Every line is voiced (`BravoVoices/round3/ship.py`).

| Chapter | Mission | Level | Page | GOOBER as it starts / as it is done |
| --- | --- | --- | --- | --- |
| 1 | Break the crystals | 1 | "The shard you brought back gave the lab an idea: bullets made of the same crystal. They should crack the giant ones that raise the dead." | "Your guns are loaded with crystal rounds. Break every crystal that falls." / "They work! Now the lab wants more crystal. Much more." |
| 2 | Guard the drill | 5 | "Crystal rounds need crystal, and the lab is out. So they built the biggest drill they could. It runs on kills, and every monster wants it." | "The drill is on its way. Keep it running. Kills are its fuel." / "Samples secured. With these, the lab can build something stronger." |
| 3 | Rescue Bravo | 10 | "With your samples the lab built the breaker. It opens the big crystals without hurting what is inside. Bravo has waited long enough." | "Kill monsters to charge the breaker. Free them one by one." / "All four are out. Welcome back, Bravo." |
| 4 | Kill the T-Rex | 15 | "Bravo is home, but the T-Rex has grown his crystal armor back. It is the purest crystal on the planet, and the lab wants it." | Not written yet |

- **The crystals that cannot be broken still cannot**: the dig's rooted violet ones (the field round Bravo) are the
  meteor's own, as Bravo's are; crystal rounds break the giant crystals that fall in a mission and the meteor shower's,
  and only the breaker opens a rooted one.
- **The rocket has no chapter yet**: it stands as a mission of its own until the story needs it.
- A chapter is never locked behind the one before by the story alone: what opens a mission stays the level (above), and
  an invited friend of any level can land in a later one, so each chapter's words read on their own.

#### The roots: which map each mission is on (the user's, 2026-12-22; decided, NOT in the game)

The table above is what the game says today, every mission on the Fossil Dig. It changes to this, because a player who has just
left Bravo shut in crystal at the dig would land there again and find neither crystals nor Bravo, with the T-Rex they had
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
| 2. Guard the drill | the cave | Spider Queen | Shooting Bravo's crystal open would hurt them. The breaker opens it safely, and needs the purest crystal, deeper than anybody can walk |
| 3. Rescue Bravo | the dig, as the tutorial left it | T-Rex | It no longer grows back, and the breaker is made |
| 4. Kill the T-Rex | the dig | T-Rex | His green heart is his own: cutting the roots did not stop him |
| 5. The third boss | a farm grown over into a jungle, on other land | the Gardener (Pumpkin Head) | A root came up far away, and he grows the crystals on purpose |

- **The cave is on the dig's island and runs under the dig.** The crystals sealed the pit, so the way in is an old mine on the island's
  other side. On the mission map the pins stand in two groups, the mine's (chapters 1 and 2) and the dig's (3 and 4), with a mine
  entrance drawn on the ground (`isle.py`'s `SITES`, Data/Missions' `At`). On the real planet the island is a speck, and both
  launches fall on nearly the same spot: that is fine. The farm is far off, which is its point.
- **Page 1, draft**: "Crystal rounds can crack Bravo's prison, but it grows right back. Something under the dig is feeding it. Go
  down and destroy it." GOOBER's two lines for it are written and recorded again ("every crystal that falls", "They work! Now the
  lab wants more crystal" no longer hold). The drill's page is written again; its two voiced lines still work.
- **In the cave the crystals burst out of the floor and walls**: nothing can fall there. The meteor shower is off or changed on it.
- **The bosses trade places with their equipment**: PlanEquipment.md section "The Queen comes first".
- Proposed, not answered: the switch waits until Rescue Bravo is built (else nobody plays the dig after the tutorial; the T-Rex's
  mission is not built either); Bravo's level 10 -> about 7, being about 9 runs away, all in the cave; a violet vein across the
  planet joining the places, lit as the player gets on.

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
- What opens a mission is the host's level: whoever they invite comes along (section 2).
- If the host leaves while choosing, the next member is the host and the map stays up.
- Server: joining by invite during `Choosing`, a vote a member (the mission's id, checked against what is offered) sent to the party.

### The countdown's two buttons

The user's (2026-12-16): "a single 'add' would be good and a 'start now' too if the player has more than 3 seconds". Either side of the
queue's clock, **the host's alone** (the server checks it is the host's pad and that it is open):

- **+15s**, once a party: what it adds flies into the clock and the button goes. **A party that fills does not cut short the time its host
  added** (`shortenIfFull` drops it to 3 s otherwise): they start it themselves. It can be pressed in the last 3 s of a full party too.
- **START NOW**, while more than 3 s are left: the clock falls to `FULL_COUNTDOWN_SECONDS` (3), so everybody still sees it go.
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
into the Game place** (`put_mega.py`), its sounds stand-ins. Kill the T-Rex and Rescue Bravo stand on the planet locked, COMING SOON. The user plays the pods at every 20 waves after the mission for now. Not yet: the giant crystal's own model and sounds, the
map's own sounds, the return (step 4), analytics of what is picked, the offer changing every two hours (it needs more than one
mission), a globe picture without poles.

| | What | Why then |
| --- | --- | --- |
| 1 | Break the crystals on Baseplate, the HUD's goal, pods only once it is done, its console commands | If doing a mission and choosing to leave is not fun, the planet does not save it |
| 2 | Its pay, the waves' pay, the difficulties' unlock, through `run.luau` | Before anybody earns it |
| 3 | The map screen with two missions (crystals, the drill) | Two is the least a choice needs |
| 4 | The return: CLEARED, the place healed, the new one | The reason to come back |
| 5 | Bravo's mission with the dig, then the T-Rex's | Content on a thing that works |

Analytics from the first: mission picked, each stage done, done, extracted or stayed, and where squads fall.

## 8. Open decisions

1. **The screen's look**, from the films.
2. **The daily missions' new name**: decided, ORDERS (section 5).
3. **What opens a harder difficulty**: decided, bosses (section 4).
4. **How often the pods come once the mission is done**: every 20 waves, after each boss (the user's, 2026-12-16: "leave it to 20 waves
   right now").
5. **The sounds**: the films use the game's own files as stand-ins; a listening round before any is wired (Sounds.md 8).
