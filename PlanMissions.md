# Missions on a planet map (plan)

A run gets a goal and an ending: the host picks a **mission** on a 3D planet, the squad drops in, does it, and only then
the pods come to take them home, or they stay for more. Asked for 2026-12-16 ("like in Helldivers 2"; "only give the
option to extract when the player finished its mission"). **Nothing is built in the game.** The screen is filmed as a
mock-up and waits for the user's eye.

**The mock-up** (`Assets/ui/missionmap/`, its README first): `preview/pick.mp4` (15.6 s: the screen opens, a mission
picked, Hell, the globe flung by hand, another pick, CREATE) `preview/return.mp4` (9.2 s: back from a mission done) and
`preview/trip.mp4` (30 s: the whole trip, from the pod to the map, friends invited and voting, back to the pods, the clock's two buttons
and the launch).
The globe is the lobby's own in ror, the screen the game's own UI parts in rur.

## 1. The run

1. **Drop in with one goal**, on the HUD from landing to the end (RESCUE BRAVO 0 / 4), on the events' panel.
2. **The waves go on as now.** The mission is done on the map in the middle of them, in three or four stages. Today's
   events stay as optional extras between the stages.
3. **The mission done, the pods come**: today's rest (`RestService`, 45 s, EXTRACT at the pod's door, a full pod lifts
   off), opened by the mission instead of by a boss.
4. **Extract or stay.** Staying is today's survival: pods again after each boss, each boss beaten adding its
   `EXTRACT_BONUS_PER_BOSS` (20%).

Rules:

- **No pods before the mission is done**, a boss's fall included: the rest after it is the mission's to give.
- **A mission is never failed, only delayed.** A stage lost (the drill broken, a trooper dragged off) comes back a few
  waves later. With no way home until it is done, one that could be lost for good would leave a squad with nothing to do but die.
- **Dying keeps what was earned**, as now; what is lost is the mission's prize and the extract bonus.
- **Survival is no longer a mode of its own**, it is what comes after the mission. Waves count from the first, so the
  wave records and their boards stay as they are.
- **One thing at a time** holds: a stage is the run's event while it is on, never with a boss, the upgrade pod or
  another event, and a boss due waits for it.

**How long** (`tools/lune/run.luau`, the average player, Normal): the wave 20 boss comes at about 9:00 solo and 6:40 for
four, and takes about 3:00 and 2:30. The upgrade pod comes at waves 5, 10 and 15. So the stages start at about waves 3, 7,
12 and 17: a three-stage mission is done by about wave 13 (5 minutes solo) and **the first choice is whether to
leave before the boss**, which the game has never asked. Kill the T-Rex ends with him, at wave 20.

## 2. The missions

Each is a goal of its own, never an event with a longer name: it needs stages, its own place on the map and an end to
remember.

| Mission | Goal on the HUD | Stages | Built from | New |
| --- | --- | --- | --- | --- |
| **Break the crystals** | CRYSTALS 0 / 6 | Two giant crystals at a time, far apart. Each wakes stronger dead round it until broken; the last one blows and throws the whole crowd down | Cursed Totem (raises monsters), the meteor's crystal (mined from near) | The giant crystal, the last one's end |
| **Guard the drill** | SITES 0 / 3 | The drill lands, digs, lifts and flies to the next site; the squad crosses the map under it. The third site strikes the big vein | Gem Drill | Its move between sites |
| **Kill the T-Rex** | FIND HIM, WAKE HIM, BEAT HIM | His bones lie under mounds over the map; dug up, they shake the ground closer each time; then he comes out, at wave 20 | Treasure Hunt's mounds, the boss | Bones, his waking |
| **Rescue Bravo** (story) | BRAVO 0 / 4 | PlanTutorial.md section 3b, as it stands | Pods, the edge marks | The troopers, the dig map |

Order to make them: crystals (nearly all of it exists, and it is the fiction's own: the crystals wake the dead), the
drill, the T-Rex, Bravo with the dig.

**A map with three missions plays as three maps**, which is the point for a team of one. A mission is a map and a goal;
only `Baseplate` is in `MapsCore.LIST` today, so every pin leads there until the dig is built.

## 3. The map screen

In place of CREATE PARTY's MODE and MAP. Difficulty, party size, access and CREATE stay as they are.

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
  pods"; film `Assets/ui/missionmap/preview/trip.mp4`). On the pad the host is sat in a pod, as today; the view drops through the
  floor onto the planet, which is the map. **CREATE locks on the place** (the brackets close from far out) and the view goes back up
  through the floor to the four pods: today's queue, whole, with the black bodies and slots that open INVITE, the countdown and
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
- What somebody in the party has not opened is shut for the party, with their head on the lock (today that player could not join).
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

**Hard, Nightmare and Hell** open today at wave 50 on the one before (`DIFFICULTY_UNLOCK_WAVE`), about half an hour in
one run. Proposed: **three missions done on the one before**, shown on the card as 1 / 3. Who has wave 50 already keeps it.

## 5. What it changes elsewhere

- **The daily and weekly MISSIONS need another name**, or two things on one screen rail share a word. Proposed:
  **CHALLENGES** (the screen, the match's notice, the settings, `ESystems`' shown name; never the saved keys).
- **PlanTutorial.md** put the planet map "for much later": it is this plan now. Its section 3b is this plan's fourth
  mission; its ending (four home, then the T-Rex) is for the user to keep or split, now that he has a mission of his own.
- The achievement that says "Hard opens at wave 50 on Normal" (`AchievementsCore`).
- The map's unlock (a level and boss kills, the path under the showcase) becomes a place lighting up on the globe: the
  padlock on its pin, its unlock played there.

## 6. How it is built

**Server.** A mission is a family of kinds under one system: `MissionsService` with `Kinds` (`Crystals`, `Drill`, `Boss`,
`Rescue`), each answering the events' kind of contract (`Step`, `Clear`, `PlayerLeft`, plus its stages), and
`Data/Missions` for names, places, pictures, stage waves and pay. It asks `EventsService` for the slot so the one thing at
a time rule stays in one place. `MissionsCore` (global) works out the offer from the clock and what opens what.
`RoundService` owes a rest when a mission says it is done, as it does for a boss (`setRestOwed`), and after a boss only
once the mission is. The pad's token carries the mission (`TJoinData.TMessage`), checked again by the lobby's server on CREATE.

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

| | What | Why then |
| --- | --- | --- |
| 1 | Break the crystals on Baseplate, the HUD's goal, pods only once it is done, its console commands | If doing a mission and choosing to leave is not fun, the planet does not save it |
| 2 | Its pay, the waves' pay, the difficulties' unlock, through `run.luau` | Before anybody earns it |
| 3 | The map screen with two missions (crystals, the drill) | Two is the least a choice needs |
| 4 | The return: CLEARED, the place healed, the new one | The reason to come back |
| 5 | The T-Rex's mission, then Bravo's with the dig | Content on a thing that works |

Analytics from the first: mission picked, each stage done, done, extracted or stayed, and where squads fall.

## 8. Open decisions

1. **The screen's look**, from the films.
2. **The daily missions' new name**: CHALLENGES (proposed).
3. **What opens a harder difficulty**: three missions (proposed), or wave 50 as now.
4. **How the Bravo mission ends**: with the four home (proposed, the T-Rex being a mission of his own), or with the
   T-Rex after them, as PlanTutorial.md has it.
5. **The sounds**: the films use the game's own files as stand-ins; a listening round before any is wired (Sounds.md 8).
