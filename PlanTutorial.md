# Tutorial plan: "The Commander Goes Down"

A new player's first session: an intro cinematic, about two and a half minutes of scripted play on the game's real
systems told as one story (no wave count), an escape cinematic, results, and one step in the lobby. Proposed
2026-12-12, reframed 2026-12-13 (the player is the commander, the first map has a rescue, the run is a story; the pod
in place of the aircraft, section 4b) and 2026-12-15 (what is happening and why: a meteor fell on the dig and its
crystals woke the dead, sections 1 and 2); built so far: the upgrade pod waits for the rest after a boss, and (2026-12-14) the pod's model, the pods'
arrival and in-world extraction in real runs with the aircraft retired, and the lobby's drop bays (section 4b,
Architecture.md "The drop pods" and "The drop bays").

**Two offline mockups** (remade 2026-12-15 with the meteor and the finished models, and again the same day on the user's corrections; `Assets/cinematics/intro/README.md`
says what is a stand-in and how to film them again), filmed in ree and ror with the game's own mummies, painted T-Rex,
drop pod, meteor and crystals, planet, satellite and caller, the commander's headset on the player's own avatar and
Bravo in its kit, on stand-in sets:

- `Assets/cinematics/intro/preview/intro.mp4` (73 s): section 2, the six shots as written.
- `Assets/cinematics/intro/preview/ending.mp4` (75 s): the survivor, the wave and the minigun hold, the T-Rex's charge
  and the slow motion, the Orbital Cannon scene, the run back (section 3's last beats), and the escape (section 4).

Their voices are wordless stand-ins made in code (the words are subtitles), waiting on the voice round. In them
Bravo's four are REYES (squad lead, the survivor), KANE (heavy), MIRA (scout) and DOC (medic), and the ultimate's key
is F: stand-ins for open decision 2 and the real keybind.

Sources: Survive a Million Monkeys' first session, studied second by second in `../Ballarc/PlanTutorial.md` section 2
(its rules in "The rules we take from it" apply here as written), Ballarc's tutorial rounds (sections "Round 2" to
"Round 10" there: every fix the user asked for in its play-throughs), memory: onboarding is action first, and for the
rescue, the fantasy of 99 Nights in the Forest (bring the lost ones home; finishing that is the game's ending). And Road
to Area 51's opening (studied 2026-12-15 from a recording; its words not heard): **normal life first and then what
breaks it, a story that can be followed with the sound off, one goal said again and again** until the HUD shows it.
**Nothing is taken that reads as theirs**: no counter climbing to a million, no four children, no forest.

**The goal:** the new player feels like the protagonist of the game's story, is caught by the opening before they are
handed control, never stands around, never dies, never reads a paragraph, and lands in the lobby wanting the next run
because **people are still down there**.

---

## 1. The fiction: what fell, and the commander who goes down

**What is happening** (the user's, 2026-12-15): **a meteor full of crystals came down on a fossil dig, and what was
buried there got up.** It is the game's own meteor and its own crystals (the meteor shower, the Gem Drill), so every
meteor in a run is more of the same thing. In a line, for the game's page too: *"A meteor hit the dig, and everything
buried there woke up. Squad Bravo is still down there."* From it:

- **The dig is where it began.** The crystals' light has run out over the planet from there by the time the commander
  looks down: the other squads are down all over it, which is why nobody is left to send.
- **What the crystals wake is what was dead in the ground**: the mummies, the statues, the fossils, the T-Rex in the
  dig's own pit, whose stones light as the meteor's do. A later map's monsters get up out of what is buried there.
- **Never explained in words.** The player sees it fall, sees the hand come up, sees the planet. No narrator, no text.

Three systems already come from orbit: the upgrade pod falls from it (UpgradesService), the Human's ultimate is the
Orbital Cannon, and the aircraft brings squads in and takes them out (HeliService). They read as **a station in orbit
over a planet being overrun, dropping squads on missions**. The tutorial tells that out loud:

- **The player is the commander** on the station. They send squads down and hear them on the radio.
- **Squad Bravo**, four troopers (a full squad, as four players fill a map), went down to the first map. The player hears it go wrong: the shouts, the screams, the
  radio cut, and the four lines of vitals on the screen going dark one by one. Then **one comes back, thin and slow: 1
  SIGNAL, WEAK**. Four screams and four dead lines read as four deaths, and RESCUE BRAVO came out of nowhere; now the
  commander goes down for somebody who is alive.
- **Nobody is left to send, so the commander goes down themself.** That is the aura: the one in charge, who could stay
  safe, takes the last pod.
- **Bravo is alive down there**, and bringing them home is the first map's goal (section 3b): the tutorial saves the
  first of them, the other three are why the player comes back. Saving all four is the map's ending, the thing a
  speedrunner races.
- What helps them comes from the same orbit: upgrade pods, the max gun, the Orbital Cannon. **The squad comes down and
  goes home the same way: in pods, one a player**, with a window and a seat (section 4b), in place of the aircraft. A
  run is picked as a mission on a map of the planet (asked for 2026-12-16: PlanMissions.md), which is not part of this
  plan.

The first map is **a fossil dig in a desert canyon**: Bravo was on guard there, bored, when the meteor fell on it. Red
rock at dusk (the mockup's tuned orange light), floodlights, scaffolds, cranes, half-dug bones, the meteor's crater and
its biggest crystals in the pit round the T-Rex's grave, more of them down the walls, the crew's trucks and camp. The canyon walls are the natural edge (`Blockers`);
the floor is open for the bake. Built to Maps.md (real scale; nowhere a player stands that the monsters cannot follow).

**The commander never speaks.** The star is the player's own avatar, and any voice would be the wrong one for most
players: everything the commander says, they say with their body (a punch on the desk, a nod, a wave of the hand).

The station's voice is **the Pilot**, the voice the aircraft's scenes already have (`HeliController/Timeline`'s `PILOT`
lines): it talks to the commander, from the first line to the lobby. With the aircraft gone, the Pilot is the one on
the station who flies the pods down and back. Bravo's troopers are voices on the radio and, once
saved, bodies in the world; no other new character.

The user's first idea was a pod from the sky. It stays, as **the punchline of the cinematic**: alone it is a flashy
spawn; after the player has heard Bravo go dark, the landing is a rescue.

---

## 2. Intro cinematic (about 70 s, hold to skip)

Client only, on the Game place, opening as the teleport's loading screen leaves. The match is held
(`CutsceneService`); HOLD TO SKIP is `CutsceneController`'s plate. Radio words are subtitles, **one line on screen at a
time**, each gone before the next, and the story reads without them. The sound carries this intro more than any other
scene in the game: the radio is the story.

| # | Shot | Seconds | What it does |
| --- | --- | --- | --- |
| 1 | **What fell.** A quiet evening at the dig, no title. Bravo bored on guard, one sat on a crate. "Command, Bravo. All quiet down here." The sky lights: **a meteor** comes over the canyon's wall, violet through its breaks, and hits the pit; the floodlights die. In the crater **crystals shoot up** round the T-Rex's skull; they pulse, once, twice, and on the second beat **its own stones light and its eyes glint**; it does not move, it is in the ground to its jaw. By a trooper's boot the sand stirs and **a wrapped hand comes up**. The lens lifts: they are climbing out everywhere, the four back to back. "...Command?" | 12 | What is happening, with no word of it: normal life, then what broke it |
| 2 | **Bravo's stand.** The four back to back and facing out, each with a gun of their own (Reyes the SCAR, Kane the Machine Gun, Mira the Sniper, Doc the Pump Shotgun), dropping the dead that close round them as they do in a match. "Command, Bravo! Contact, all sides!" The ground shakes; **the T-Rex pulls itself out of the pit** and roars into their lights. Nothing stops for it: the dead keep coming, two of the four turn to it and two keep firing. Hard cut on the roar. | 10 | The stakes, the enemies, the boss as a promise, Bravo as people |
| 3 | **The command deck.** Silence after the roar, then the radio again, small and far. The commander from behind, at the big screen, headset on, hands on the metal desk; four lines of vitals beating, a name on each. Over the radio: shouting, the T-Rex, screams cut short. **One line at a time goes flat and then dark**, SIGNAL LOST stamped red, a hard cut of the sound with each. The last voice: "Commander... anyone..." and static. All four dark, the headset's lamps red. A beat of silence; then **the commander punches the desk**: a dent, the picture jumps, a clang; the red alarm starts on it. And then **one beat in the headset**: its lamps turn amber, the head comes up, Reyes's line is back, thin and slow, **1 SIGNAL, WEAK**. Nobody speaks. The headset comes off onto the dented desk. | 14 | The loss, heard; somebody alive; why it has to be you |
| 4 | **The decision.** Down the bay past the empty racks, not hurrying, while the station shakes. The Pilot: "Commander? There's nobody left to send." No answer. They step into the last pod, sit, fold their arms, and look up into the lens. **A title card in the boss intro's style, for them:** their name, big, and "COMMANDER". The Pilot, quieter: "...Opening the bay." | 10 | The aura beat; the player introduced like a boss |
| 5 | **The drop.** The door slams, the clamps let go, the hatch opens on the planet, the pod falls, and from space **meteors are coming down all over the planet, from every side, the crystals' light running out from each** in the planet's own pixels, the pod falling among them. A cut inside: the pod and the commander shaken as one; the Pilot: "One signal, Commander. Bring them home." Then outside through re-entry fire, speed lines, FOV wide. | 13 | How bad it is, in one picture; the goal, said once |
| 6 | **The landing.** The pod hits in the middle of the dead wandering where Bravo stood; its shockwave kills the whole ring for real and the coins burst toward them. The title slams across: **KILL ALL THE MONSTERS**. Then the rest walk in on it and surround it as they surround a player in a match (never climbing it), fists on the hull, the door still shut, the commander inside in the dark. The Decoy slot lights. | 12 | Straight into play: the first thing the player does is get out |

**The title is how, Bravo is why**: the Pilot's one line joins them. The films show no RESCUE BRAVO counter (the user's,
2026-12-15).

**The aura list** (each must survive any cut): calm while everything panics; the one in charge who goes anyway; their
own name on a boss-style card; the monsters flinching from them; walking out of fire; staying behind so another can
go; never looking back at an explosion; never a word. Every big shot of the commander stars their own avatar.

**The radio, the juice of shots 2 and 3** (each a beat of its own, never two at once):

- Bravo's lines are short, shouted, over gunfire, with a radio's band and crackle; each trooper one voice of their own,
  so the player hears four people, not one.
- Every voice that goes out is **cut mid-word by the sound itself**: static, then silence. Screams are fear and effort,
  never pain or gore (the audience is young); the cut does the work.
- Each line on the screen goes in three steps: the beat races, goes flat with a flat tone, then the line drops to dark
  with SIGNAL LOST stamped on it and the room's light dips. The commander's shoulders take each one.
- One full beat of silence after the last, before the alarm; and the line that comes back is quieter than all of it.

Rules for the scene:

- The star is the player's real body as loaded (R6, own head, worn looks through `wornLooks`), posed with authored R6
  clips that read on any avatar and any `TClass.BodySize` (`bodyFit`). Test on a blocky default, a tall one, a wide one.
- The commander's gestures are authored R6 clips like the rest (the punch on the desk, the wave to the pod, the hand
  to the sky); none is a line of text.
- Bravo's troopers are R6 bodies of their own uniform (one colour of squad kit, each with a mark: a medic's cross, a
  radio pack), client copies in shots 1 and 2.
- The horde in shots 1 and 2 and round the landing is client-only copies on the enemy rigs, **with no Highlight** (the 255
  Highlights are the living crowd's). Bodies count against the triangle budget like the real crowd: the shots are
  framed so a few dozen near copies and a far mass carry it.
- The landing ring is real enemies (spawned paused, killed by the server on the landing's beat), so the first coins
  are real coins.
- The cinematic sees past what stands in it (`Client/Utils/clearView`), runs on `Client/Utils/cameraPath`, and is
  judged on ror films before a Studio pass (VFX.md 25).
- Sounds: the quiet evening, the meteor and its crystals (their own cues in a run), the first hand out of the sand, the
  dig's guns and horde, the T-Rex's roar, Bravo's radio voices and screams, the radio's static and cuts,
  the vitals' beats and flat tones, the alarm, the pod's slam and fall, re-entry, the impact (pod / totem weight), the
  title slam, the flare. All through a listening round before wiring (Sounds.md); the voices are cast as a round of
  their own.

---

## 3. The run (about 2.5 min): one story, no waves

A tutorial run: solo, the dig, the Human class (the one with the Orbital Cannon), **the player cannot die** (health
floor 1: hits land, flash and shake, the low health look shows). There is no wave count: the HUD's goal is the
rescue, **RESCUE BRAVO 0/4**. Something new every 5 to 8 s, a kill every second, and every beat ends on a server timer
if the player does not end it first.

| Clock | Beat | The player... | Real system it teaches |
| --- | --- | --- | --- |
| 0:00 | **Out of the pod.** Shut in, the hull drummed on, the Decoy slot lit with its key. The door cracks, the Decoy is thrown out of it; the crowd jumps on it, it pops in their faces, and the door slams down on what is left. **The walk out**: low camera, the smoke, the burning pod behind them, the gun drawn, the monsters round them taking one step **back**. | throws the Decoy | Abilities: a press always does something |
| ~0:20 | **Ready up.** The upgrade pod falls from the same orbit, the real pod with its real held prompt. One card is lit, for the gun. Then a stretch of easy, juicy killing with the better gun: a stream through the camp, kills every second. If they have not fired after 3 s, the fire button (or the key) lights up. | picks, shoots | The pod, a pick never pauses; guns, Gold from kills |
| ~1:00 | **The survivor.** A Bravo trooper stumbles out of the canyon's mouth, hurt, firing back over a shoulder: "You have to run. I lost the others." The commander says nothing: **a hand to the sky**, and a pod falls behind them for the trooper (one seat a pod, section 4b), who limps off to it. The commander turns to where the trooper came from, and **takes out the minigun** (MAX MINIGUN: the ladder's top gun, at its best). | stays | The end game, previewed |
| ~1:15 | **The hold.** The horde comes out of the canyon's mouth after the trooper. The player holds it with the minigun for a short, timed stretch while the trooper reaches their pod behind them. **RESCUE BRAVO 1/4** fills as its door shuts on them; it waits, sealed, for the commander's. | holds the line | The rescue (section 3b) |
| ~1:45 | **The T-Rex.** The ground splits; the T-Rex bursts out and charges straight at the commander, maw open. Well short of them **the world slows to a crawl, never to a stop** (the user's, 2026-12-15: in stopped time a moving body looks inhuman; this way they are only faster than everything else), and the caller is already in their hand. Scripted for this moment only. The ultimate slot lights up. | | |
| ~1:50 | **The Orbital Cannon, as a scene.** The press plays it: the commander presses the button of the device in their hand; cut to space, the satellite turning and charging a giant laser, the light gathering; cut back, behind the commander, the T-Rex still coming at a crawl, and the commander's goodbye is a gesture (two fingers off the brow), no words; time comes back; the laser lands on the T-Rex. It falls apart and **stays down**, the beam burning on and dying away slowly: only the escape's last picture says it is not over (section 4). | fires the ultimate | The ultimate |
| ~2:00 | **The run back.** A few seconds to run to their own pod through the smoke, the crowd thrown flat round the laser's crater, and **hold EXTRACT at its door**: the prompt every real run's extraction uses (section 4b), taught here once. The door closes on them. | runs, holds EXTRACT | Extraction |
| ~2:05 | **Escape** (section 4) | watches (hold to skip) | |

Teach each pattern once: one ability prompt (Decoy), one ultimate prompt, one EXTRACT prompt. Foam Cannon is in the hotbar, untaught. The
slow motion's prompt keeps Ballarc's section 4.4 fallback ladder: bigger at 4 s, any shoulder or trigger on a pad at
8 s, fired for them at 12 s. The Decoy prompt in the pod has the same ladder.

---

## 3b. The rescue: the first map's goal and ending (real runs)

On the dig, every real run carries the same goal: **bring Bravo home**. It is what the map is for, and the run's win.

Since 2026-12-16 this is one of the missions a run can be (PlanMissions.md section 2): the pods come once it is done.

- **Four troopers**, each holed up in a place of their own across the map: the crane's cab, a trailer turned over in
  the camp, a ledge in the bone pit, their own pod half buried, the drill rig (four of these five, picked each run). The tutorial's
  survivor is one of them in every run (the tutorial's rescue does not carry over: each run starts with all four
  down).
- **One rescue at a time.** A trooper's call comes on the radio and an edge mark points to them; the rescue is one of
  the run's events (`EventsService/Kinds`, its own kind), so it keeps the rule: never with a boss or the upgrade pod.
- **Each rescue is a little set piece**: get there, clear what is on them, hold the prompt to free them, then hold the
  spot while an empty pod falls for them from the station (section 4b's model), the trooper gets in and it lifts off,
  the squad's last stand round it for a few seconds. Each one pays a share of the run's Gems on the spot.
- **All four home, then the T-Rex down: the map is finished.** A pod falls for each player, and Bravo's four fly beside
  theirs as they climb, a salute through a window: the run's win, with its own results screen (MAP CLEARED and the
  time).
- **For speedrunners**: the time from the landing to the last trooper home is the run's number, kept on a board of
  its own (fastest full rescue, solo and squad).
- **What it gives the player for good**: the first time they bring all four home, Bravo's mark as a look to wear and a
  line on their profile. Per run, never saved half done.

This is a design note for after the tutorial; its numbers (spots, timing, pay) are set with the map.

---

## 4. Escape cinematic (about 25 s, hold to skip)

A scene of its own (a real run's extraction is the pods' lift-off of section 4b, without the climb's scenes):

1. **Lift-off.** Two pods, the commander's and the survivor's: their boosters fire under them, a pillar of fire and
   smoke, the crater's rock thrown out, the crowd flattened in a ring. They climb out of the canyon side by side, the
   horde still coming across the sand, the T-Rex dead where the beam left it.
2. **Up through the sky** into the dark, the fire on the pods going out, the planet turning below.
3. **Inside the commander's pod**, quiet at last: the commander alone at its small window, looking down at the
   planet, melancholic. Past the window the survivor's pod flies alongside, the trooper slumped in its window, helmet
   off. Over the radio: **"We will go back for them."** The commander does not answer; a slow nod at the window. Now
   the player knows the mission.
   The crystals' light is all over the planet under them by now.
4. **The dig again**, nobody there but the wind, the T-Rex's skull on the sand. The light in the pit beats once, and **its
   eye lights**, as it did in the intro. Cut to black (the user's, 2026-12-15).
5. Results: a big first Gem payout and **BRAVO 1/4**, framed as a win, never a death screen.

---

## 4b. The pod: arrival and extraction in every run

Decided 2026-12-13. **The aircraft leaves the runs**: everybody comes down and goes home in a pod of their own, one
model for every use (the tutorial's drop and escape, each run's arrival and extraction, Bravo's rescues, the half
buried pod on the dig).

**The model** (round 1 built 2026-12-14: `Assets/models/DropPod/`, Models.md section 100, in Blockbench as the tab `DropPod`; not yet exported or in the game)**.** The upgrade pod's make (its shell's language, its blaze, its sounds: the event machines' rule), about
two avatars tall so it reads as a set piece, at 8 pixels a stud, one lean connected mesh (Models.md 42, 57, 68):

- **A window** that frames the head and chest from outside (the player's own avatar and worn looks are the star as it
  falls and lands; a seat's view shows the body) and the planet from inside (the escape).
- **A seat**, held to the seated pose rules (legs together, hands on something, an idle of its own), sized with the door
  for the biggest body (`TClass.BodySize`, the Minotaur's 1.12; `bodyFit`).
- **A door on a real hinge** (a fitting modelled as what it is), opened and shut as often as the player likes: the
  tutorial's crack and slam, the fists on the hull.
- **A ring of lights round the door** (the pod's own timer), **a plate with its player's name** on the hull, and a place
  on the hull for a second prompt.
- **Legs and boosters** under it for the landing and the lift-off.
- The scorched, half-buried Bravo pod is the same mesh sunk and tilted, never a second model.

**Arrival.** Each player's pod falls from the station, staggered so each landing reads, round one spot on the floor
(the upgrade pod's spot rules: any map, no helipad needed). The doors open, the players step out, and the empty pods
lift back to orbit: nothing stays on the baked map, so no pod is ever a place the monsters cannot follow.

**Extraction, in the world.** The rest after each boss (`RestService`) becomes a scene in the world, not a button:

- As the rest opens, a pod falls a few studs from each player, its player's name on its hull and an edge mark to it.
- **The timer is on the pod**: its ring of lights goes out one by one, its sound more urgent as the last ones go. The
  host's PAUSE stays on the HUD, as now.
- **EXTRACT**: a held prompt at the door (the house look; the held prompts every upgrade pod already teaches). The
  player sits inside, seen through the window, and may get out again until the rest ends (a pick changes until then,
  as now).
- **Refusing needs nothing**: a pod nobody gets into flies away empty when the rest ends, as no pick keeps going today.
  So only getting in is taught (the tutorial's run back), and nothing that refuses has to be.
- **SEND IT BACK**: a second held prompt on the hull, for whoever wants the rest over sooner; never taught, and
  ignoring it costs nothing.
- **The rest ends** when its timer runs out or everybody has chosen (in a pod, or theirs sent back): the full pods lift
  off together in one scene, the empty ones fly off, and the run goes on for whoever stayed.
- **Never by shooting the pod** (the idea weighed 2026-12-13): players fire nearly all the time, so a pod would be
  broken by accident, and a gesture used once every 20 waves would never be remembered.
- **The upgrade pod waits for the rest** (built 2026-12-13): a boss's fall holds it until the rest and any extraction
  are over (`RoundService.IsRestTime`), so it never lands among the players choosing whether to go.

The Nighthawk's code left the tree with the pods' scenes (2026-12-14: `Assets/models/Heli/game_src/`); its model and
the maps' helipads stay in the place, the helipad as the floor the arrival lands on.

**The lobby** (asked for 2026-12-14): each pad's ship is a drop bay of four pods. A party's members sit in them, each
in a pose of its own, and as the countdown ends the hatches open and the pods fall toward the planet, as shot 5
does.

---

## 5. The lobby

The same Pilot portrait and card, bottom centre, two lines at most, one lit target at a time:

1. **A free first thing** (proposal: the second ladder gun, or Gems enough to buy it), taken through the real screen.
2. **PLAY**, lit, with Bravo's three still down there on it.

Daily rewards, missions, the shop and the Index are not taught in the first session.

---

## 6. What exists and what is new

**Exists:** scene cameras (`cameraPath`, `clearView`), `CutsceneService` holding the match and its hold-to-skip vote,
the boss intro and its title card (`BossIntroController`), the T-Rex fight, the extraction scene and the aircraft
(to be retired, section 4b), the rest after each boss and its picks (`RestService`),
slow motion (`TimeService.SlowMotion`), the upgrade pod's orbit drop and landing (`upgradePodShow`), the Pilot as a
speaker, the run's events and their edge marks, `TProfile.Tutorial.Step` (saved, read by nothing), the lobby's
JoinData token for the teleport.

**New:**

| Piece | Kind |
| --- | --- |
| The tutorial flag on the run (from the JoinData message), health floor, no leaderboard or mission credit | Server |
| A tutorial run driver: beat clock, scripted spawns (no waves), the Decoy in the pod, the scripted card, the survivor and the hold, the max gun, the T-Rex's charge and the slow motion, the meter fill, the run's end | Server, one run's lifetime |
| The Orbital Cannon's tutorial scene (the device, the satellite charging, the gesture, the laser on a T-Rex that lives) and the escape cinematic (lift-off, the climb, the pod's window) | Client |
| The pods' arrival and in-world extraction (section 4b): a pod a player, the EXTRACT and SEND IT BACK prompts, the ring of lights as the rest's timer, the lift-off scene; the aircraft out of runs | Server and client |
| The rescue as an event kind (section 3b): spots, the call, the prompt, the rescue pod, the pay, the map's win and its time | Server and client |
| The survivor: a trooper who comes in, takes the commander's sign, limps to the pod that falls for them | Server and client |
| The new player's first lobby join sends them straight to the tutorial (no menu before the fun) | Lobby server |
| The intro scene: shots, events, the player's body and clips, the radio and its subtitles, the title card, the landing ring | Client |
| The guide card with the Pilot's portrait, the spotlight (dim, one lit target, key on the target) | Client UI, shared with the lobby |
| Made: the commander's headset (Models.md 105), the pod (100), Bravo's kit (`Equipment/blocky/make_bravo.py`), the satellite and the caller (103), the planet (`Assets/models/Lobby/Planet`), the meteor and its crystals (78, 79; the story's are several times the run's size). To make: the command deck and its vitals screen, the drop bay set, the crystals' light over the planet, the dig site (the first map, which shots 1, 2 and the landing are filmed on) | Models, map |
| R6 clips: the commander at the console, the punch on the desk, the headset off, the walk to the pod, sit calm, look up, the Decoy thrown from the door, the walk out, the draw, the wave to the pod, the minigun drawn, the device, the two-finger goodbye, the run back, getting into and out of the pod, sat in it, the look out of the window; the troopers' fight, the survivor's stumble and limp, slumped in the pod | Animations |
| The scenes' sounds, and the voices (four troopers, the Pilot; the commander has none) | Listening round, a voice round |

---

## 7. Analytics

Log each step when it is done, named for the action: `SentToTutorial`, `ArrivedInTutorial`, `IntroDone`,
`DecoyUsed`, `PodPicked`, `SurvivorMet`, `FirstRescue`, `BossArrived`, `UltimateUsed`, `EscapeDone`, `SentToLobby`, `ArrivedInLobby`,
`FreeThing`, `PlayPressed`, `SecondRun`. In real runs on the dig: troopers brought home per run and full rescues, with
their times. At every rest: extracted, pod sent back, or pod left to fly off empty. Keep the per-platform split. The service and today's funnel are built (Analytics.md, "The onboarding
funnel": where the names go and why the version goes up with them). Ballarc's funnel lessons (its section 1) are why every beat moves on by
itself and why nothing is taught that curiosity teaches.

---

## 8. Build order

| Phase | What |
| --- | --- |
| 1 | The pod model (section 4b), then the pods' arrival and the in-world extraction in real runs, the aircraft retired |
| 2 | The tutorial flag, the driver, the scripted beats, health floor, the run's end; the intro stood in by a fade and the real landing |
| 3 | The guide card, the spotlight, the slow-motion prompt and its fallbacks |
| 4 | The survivor and the hold; the finale: the T-Rex's charge, the slow motion, the Orbital Cannon scene, the escape cinematic |
| 5 | The lobby step and the first-join teleport |
| 6 | The intro cinematic: the dig, the command deck, the bay, pod, clips, the radio, title card, sounds (filmed in ror first) |
| 7 | The rescue in real runs on the dig (section 3b), the map's win, the speedrun board |

Each phase is checked on touch, pad and keyboard, and reported as linted, played or reasoned only.

---

## 9. Open decisions

Decided: what is happening (the meteor on the dig, its crystals waking the dead; 2026-12-15), the Pilot as the station's voice, the T-Rex as the boss (stunned by the Orbital Cannon, never killed in the
tutorial), the dig as the first map, the player as the commander who never speaks, four troopers in Bravo and their
rescue as the map's goal, the tutorial as one story with no wave count, the escape by the pod, the map of the planet
in a plan of its own (PlanMissions.md); the pod in place of the aircraft, one a player, extracting by getting in and refusing by leaving it
(section 4b), the survivor in a pod of their own.

1. **The card's word:** "COMMANDER" (proposed) or the squad's call sign for the player.
2. **Bravo's four:** their names and the mark each one wears; which one is the tutorial's survivor.
3. **The voices:** generated takes or recorded actors, in a voice round.
4. **The troopers once freed in real runs:** lifted out in their pod at once (proposed) or fighting beside the squad
   until the end.
5. **The lobby's free first thing.**
6. Later, optional: the drop as a cosmetic **entrance** for real runs.
