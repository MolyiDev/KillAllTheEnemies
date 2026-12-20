# Tutorial plan: "The Commander Goes Down"

A new player's first session: an intro cinematic, about two and a half minutes of scripted play on the game's real
systems told as one story (no wave count), an escape cinematic, results, and one step in the lobby. Proposed
2026-12-12, reframed 2026-12-13 (the player is the commander, the first map has a rescue, the run is a story; the pod
in place of the aircraft, section 4b) and 2026-12-15 (what is happening and why: a meteor fell on the dig and its
crystals woke the dead, sections 1 and 2) and 2026-12-18 (**nobody is saved in the tutorial**, so the mission's BRAVO
0/4 holds: the commander finds the four shut in crystal, cannot break it, and brings back the piece of crystal that
will; sections 1, 3 and 4); built so far: the upgrade pod waits for the rest after a boss, and (2026-12-14) the pod's model, the pods'
arrival and in-world extraction in real runs with the aircraft retired, and the lobby's drop bays (section 4b,
Architecture.md "The drop pods" and "The drop bays"); and (2026-12-18) **the whole story in the game on `tutorial on`**
(Architecture.md "The tutorial's intro": since 2026-12-20 its shots 1 and 2 on the map itself, the dig, the meteor, Bravo in
their kit with their guns, the server's own dead closing on them and the T-Rex out from under his heap; the Decoy out of
the dark pod, the first weapon bought, the first wave, the
crystal field, the scan, Bravo shut in crystal, the knock, the stand with the minigun, the T-Rex out of the heap, the
Cannon's scene with the satellite and the caller, the shard, one pod, the escape and its results), every crystal the meteor crystal (the shard
its Shard prism in green), ECHO on screens only. Not built: the first join's teleport, the lobby step (section 5), the
analytics steps (section 7), new sounds (a sound round), ECHO's face on its lines (its sheet waits for the user's look
before upload).

**Two offline mockups** (remade 2026-12-15 with the meteor and the finished models, and again the same day on the user's corrections; `Assets/cinematics/intro/README.md`
says what is a stand-in and how to film them again), filmed in ree and ror with the game's own mummies, painted T-Rex,
drop pod, meteor and crystals, planet, satellite and caller, the commander's headset on the player's own avatar and
Bravo in its kit, on stand-in sets:

- `Assets/cinematics/intro/preview/intro.mp4` (73 s): section 2, the six shots as written.
- `Assets/cinematics/intro/preview/ending.mp4` (75 s): the survivor, the wave and the minigun hold, the T-Rex's charge
  and the slow motion, the Orbital Cannon scene, the run back (section 3's last beats), and the escape (section 4).
  **Filmed on the story before 2026-12-18** (a survivor saved, two pods): to film again from the crystal field on.

Their voices are wordless stand-ins made in code (the words are subtitles), waiting on the voice round. In them
Bravo's four are REYES (squad lead, the one who knocks from inside the crystal), KANE (heavy), MIRA (scout) and DOC
(medic), and the ultimate's key is F: stand-ins for open decision 2 and the real keybind.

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
- **What the crystals wake is what was dead in the ground**: the mummies, the statues, the fossils. A later map's
  monsters get up out of what is buried there.
- **The violet and the green** (the user's, 2026-12-18). The meteor's crystals are violet: they shoot up all over the
  dig, rooted in the ground back to the meteor, and they wake the dead round them. **One crystal is green**: it lands
  beside the T-Rex's fossil and gets into it. That is why the T-Rex is the boss and the rest are the horde, why his
  stones and his armor are green, and why his guards wear his green (Models.md, the Fossil Guard).
- **The crystal swallows what it catches.** It shut Bravo in where they stood, alive, and nothing gets through it: no
  bullet, no radio. That is what SIGNAL LOST was, and nobody on the station could have known it.
- **Only something as strong as the Orbital Cannon breaks it**, and the Cannon would kill whoever is inside. The
  tutorial brings back the first piece anything has broken, a shard of the T-Rex's green armor, and the station's lab
  learns from it: **crystal rounds** (every gun in every real run, which is why players break crystals in Break the
  Crystals and mine the meteor shower's) and later **the breaker** that opens a crystal without hurting who is in it
  (PlanMissions.md section 2, "The story through the missions").
- **Never explained in words.** The player sees it fall, sees the hand come up, sees the planet. No narrator, no text.

Three systems already come from orbit: the upgrade pod falls from it (UpgradesService), the Human's ultimate is the
Orbital Cannon, and the aircraft brings squads in and takes them out (HeliService). They read as **a station in orbit
over a planet being overrun, dropping squads on missions**. The tutorial tells that out loud:

- **The player is the commander** on the station. They send squads down and hear them on the radio.
- **Squad Bravo**, four troopers (a full squad, as four players fill a map), went down to the first map. The player hears it go wrong: the shouts, the screams, the
  radio cut, and the four lines of vitals on the screen going dark one by one. **All four stay dark** (the user's,
  2026-12-17: the line that came back was taken out): the commander goes down not knowing, and the scan in the crystal
  field (section 3) is the first anybody learns that they are alive. **The lines never come back**: nobody is taken out
  of a crystal in the tutorial.
- **Nobody is left to send, so the commander goes down themself.** That is the aura: the one in charge, who could stay
  safe, goes. **The station has pods; what it has run out of is people.** The commander's plan is a good one, and
  ECHO says it: go down, find them, call pods down for all five. It fails only on what nobody knew, the crystal.
- **The tutorial finds Bravo and saves nobody** (the user's, 2026-12-18, so the mission's BRAVO 0/4 is honest).
  ECHO's line in shot 5 has two halves, "Find them" and "Bring them home": the tutorial does the first, every real run
  the second. The trip is worth it for two things: **the four are alive and seen**, and **the commander brings back
  the shard** that crystal rounds and the breaker are made from. Saving all four is the first map's ending (section
  3b), the thing a speedrunner races.
- What helps them comes from the same orbit: the max gun, the Orbital Cannon, and in real runs upgrade pods. **The squad comes down and
  goes home the same way: in pods, one a player**, with a window and a seat (section 4b), in place of the aircraft. A
  run is picked as a mission on a map of the planet (asked for 2026-12-16: PlanMissions.md), which is not part of this
  plan.

The first map is **a fossil dig in a desert canyon**: Bravo was on guard there, bored, when the meteor fell on it. Red
rock at dusk (the mockup's tuned orange light), floodlights, scaffolds, cranes, half-dug bones, the meteor's crater and
its biggest crystals in the pit round the T-Rex's grave, more of them down the walls, the crew's trucks and camp. The canyon walls are the natural edge (`Blockers`);
the floor is open for the bake. **The floor is one open field** (the user's, 2026-12-18): nothing on it is hidden or
searched for. Since the meteor it is **a field of violet crystals**, dozens of every size standing over it, all alike,
Bravo's four among them where they made their stand by the pit; a body stands and walks round each like any prop. Built to Maps.md (real scale; nowhere a player stands that the monsters cannot follow).

**The commander never speaks.** The star is the player's own avatar, and any voice would be the wrong one for most
players: everything the commander says, they say with their body (a punch on the desk, a nod, a wave of the hand).

**ECHO, the station's AI** (the user's, 2026-12-18; the name proposed, open decision 7), in place of the Pilot the
aircraft's scenes had. It talks to the commander from the first line to the lobby, and flies the pods down and back.
Bravo's troopers stay voices on the radio (the radio cutting out is their story) and, once saved, bodies in the world;
no other new character.

- **The station is the commander and ECHO**: every trooper is down on the planet, so "nobody left to send" is
  literal.
- **Its body is the trader robot** (PlanMonetization.md section 8): the giant butler, its screen face and cyan eyes,
  hovering on its thruster. It is in the station with the commander, and the same robot comes down at the rest after a
  boss in real runs. **It never goes down for Bravo itself**: it is built to serve and to trade, not to fight (no gun;
  against the horde it would be one more body in a crystal), and somebody has to fly the pods home. The first time it
  lands at a rest is the first safe moment, and the player has seen it stay behind.
- **Its face shows how it feels**, so the silent commander has someone to play against: worried, scared, glad,
  alarmed, sad, determined, thinking and neutral, with blinks and a mouth that moves with its voice. **It feels, the
  commander acts**: the commander stays calm, ECHO carries the fear and the joy. The face changes on a line or a beat,
  never fidgeting; never a joke over a sad beat; never a turn to evil: it is the player's ally.
- **One face for every place**: one sheet of pixel faces, shown on the robot's head, on the station's screens, on the
  pod's small screen, and as the guide card's portrait in the run, the lobby and the mission cards. Far from the
  station it is the same face, small: it stayed behind. Drawn as frames of one picture swapped on a beat, in a
  ScreenGui of its own (the HUD's split by how often each part is written).
- **Its voice is a machine's**: sounds made in code with each line as a subtitle (as the films' wordless stand-ins
  are), so the story reads with the sound off and every language reads it, with no actors and nothing that sounds
  almost human. Made by Sounds.md 8 like any sound, one voice of its own, and each mood its own colour of it.
- **On screen, the robot is framed to the side and behind the commander**: it is giant (about two and a half avatars
  from its waist to its cap), and the commander is the star.

The user's first idea was a pod from the sky. It stays, as **the punchline of the cinematic**: alone it is a flashy
spawn; after the player has heard Bravo go dark, the landing is a rescue.

---

## The scenes, numbered

The tutorial's cinematic in 13 scenes, so a fault is named by its number ("scene 3 at 7.5 s"). While any of them plays
in Studio, its number, name and seconds into it are in the screen's top right corner (`station scenes` hides or shows
it; elsewhere it starts hidden). The numbers are `StationController/Scenes`'s list, which reads each edge off the
part's own beats (`Dig.T`, `Scene.T`, `Landing.T`, `Escape.T`, the Cannon's press), so a beat moved moves its scene's
edge with it.

**A session working on a scene** finds its code under the `Scene N` banners and markers in the files its row names
(`grep -n "Scene 3" src/Game/Client/Controllers/StationController/*.luau`), changes what is under them, and leaves the
other scenes' code and beats alone. Scenes share a file where they share one object on one clock (the dig's four and
the T-Rex across 1 and 2, the station's room and pod across 3 to 5, the landing's pod across 6 and 7, the escape's pod
across 11 to 13): that continuity across the cuts is why they are not a file each. What is shared needs care, and a
change there is checked in every scene it serves: a part's `New`, its `Step` (it steps what runs across the cuts), its
helpers (`ease`, `span`, `shake`, `once`), and its beat table (a beat moved moves every later beat derived from it, as
`Scene.T`'s pod beats come from `DESK_END`).

**`tutorial scene <n>` plays from scene n**: the run starts over as the tutorial's, from that scene's first frame. The
intro's scenes (1 to 7) are run on to on its client in one frame (`StationController`'s skip: its lines unsaid, the
one-shot sounds and the bursts it set off stopped, the beds it would hear left playing), so the server's crowd, the
crystals and the pod stand as they would. Past the intro the server sets the story up (`TutorialService`'s
`jumpStory`: the pistol and the Double Barrel bought, the minigun, Bravo lit): 8 starts at the scan, 9 at the stand's
end (the T-Rex's intro plays first, hold to skip it), 10 the same with the Cannon called as its prompt comes up, 11 to
13 at the one pod's door with the escape run on to the scene. `tutorial on` is scene 1. Scenes 3 to 7 also play alone
on `station play` (no dig, nobody raised; `station play <seconds>` holds there).

| # | Scene | From, to (the part's own beats) | What is in it | Open |
| --- | --- | --- | --- | --- |
| 1 | THE QUIET EVENING | dig 0 to `Dig.T.SHOT2` | Bravo at ease before the pit (Mira looking her rifle over), the meteor in the T-Rex's green followed down out of the sky, the four thrown by the blast (Mira's rifle knocked onto the sand), the crystals shooting up, the green shard out of the crater into the T-Rex's skull, its two beats, sunk in and his stones and eyes waking green, the crystal past Mira beating quicker and letting go and the hand out of the sand beside it, every crystal round them letting go as the dead climb out on every side, "...Command?" | `StationController/Dig`; the crystals: `TutorialController`'s `OnDigBeat`; the crowd: `TutorialService`'s `digBeat`, `stepDig` |
| 2 | BRAVO'S STAND | `Dig.T.SHOT2` to `Dig.LENGTH` | The four back to back firing (jolted by the quake), the T-Rex pulling himself together out of his heap (his Rebuild, no roar), his dive straight from it, his crack racing at them under the sand, up before them (the four thrown back, all turning their guns on him) and his one roar on his Summon's own Roar marker (the four leaning back from it, holding fire), hard cut | as 1, and `Client/Utils/bravoSquad` |
| 3 | THE COMMAND DECK | station 0 to `Scene.T.DESK_END` | The four vitals going dark (and their four on the FOSSIL DIG map beside it, the dead closing on them), the punch through the desk, the headset torn off and thrown, ECHO readying the pod unasked and the way to it lit down the room behind them | `StationController/Scene` (its `LOSSES` and desk beats), `Screens`, `Punch`, `Headset`, `Room`, `Commander`, `Cues` |
| 4 | TO THE POD | `Scene.T.DESK_END` to `Scene.T.LAUNCH` | The walk down the bay, into the pod, sat, the name card, ECHO's line | `Scene` (the walk and the pod), `Commander`, `Overlay.Card` |
| 5 | THE DROP | `Scene.T.LAUNCH` to the fall's end | The hatch, the pod falling at the planet under the meteors, the re-entry fire with ECHO's one line | `Scene` (from LAUNCH), `Fall`, `Planet`, `Rain`, `Space`, `Impacts` |
| 6 | THE LANDING | landing 0 to `Landing.T.CUT_INSIDE` | The pod comes down among the dead, the blast kills the ring, the title, the rest walk in on it | `StationController/Landing`, `Overlay.Title`; the ring: `TutorialService`'s `hit` |
| 7 | THE DECOY | `Landing.T.CUT_INSIDE` to the hand back | In the dark pod, the Decoy's prompt and the wait, the doll thrown out, the walk out, the camera onto the player's view | `Landing` (from CUT_INSIDE), `StationController`'s `waitForDecoy`, `pressDecoy`, `handBack`, `leave`; `TutorialService`'s `throwDecoy`, `open` |
| 8 | THE SCAN | the Scan moment | The caller raised, the shockwave over the field, Bravo lit in their crystals | `StationController/Moments` (Scan), `TutorialController/Scan`; `TutorialService`'s `stepStory` (Scan) |
| 9 | THE T-REX'S CHARGE | the Cannon moment, up to the press | He bursts out before the commander, the slow motion, the caller in hand, the Cannon's prompt | `StationController/Cannon` (before `PressAt`); `TutorialController`'s `cannonScene`; `TutorialService`'s `charge`, `rexSpot` |
| 10 | THE ORBITAL CANNON | from the press to the hand back | The thumb on the button, the satellite and its ray, the salute, the beam, the shard caught | `Cannon` (from `PressAt`), `Satellite`, `GlobalClient/Utils/cannonRayFx`; `TutorialService`'s `rexDown` |
| 11 | LIFT-OFF | escape 0 to `Escape.T.CUT_SPACE` | In, the door shut, the pod out of the canyon on its fire | `StationController/Escape`; `TutorialController`'s `onEscape`, `TutorialService`'s `board` |
| 12 | OVER THE PLANET | `Escape.T.CUT_SPACE` to `Escape.T.CUT_DIG` | The pod over the lit planet, the commander at the window with the shard, ECHO's line, the nod | `Escape` |
| 13 | THE DIG, AFTER | `Escape.T.CUT_DIG` to the results | The knock in Reyes's crystal, the T-Rex's crystal beating and his eye lighting, black | `Escape`; the results after it: `TutorialController/Screens` |

What is between the scenes (the run's beats, played with the player's own camera: the first guns, the stand, the one
pod) is section 3's table, not a scene.

## 2. Intro cinematic (about 70 s, hold to skip)

Client only, on the Game place, opening as the teleport's loading screen leaves. The match is held
(`CutsceneService`); HOLD TO SKIP is `CutsceneController`'s plate. Radio words are subtitles, **one line on screen at a
time**, each gone before the next, and the story reads without them. The sound carries this intro more than any other
scene in the game: the radio is the story.

| # | Shot | Seconds | What it does |
| --- | --- | --- | --- |
| 1 | **What fell.** A quiet evening at the dig, no title. Bravo bored on guard, one sat on a crate. "Command, Bravo. All quiet down here." The sky lights: **a meteor** comes over the canyon's wall, violet through its breaks, and hits the pit; the floodlights die. **Violet crystals shoot up** all over the dig. One piece is not like the rest: **a green crystal** lands by itself beside the T-Rex's skull, pulses once, twice, and on the second beat **sinks into the bone**; the skull's own stones light green and its eye glints; it does not move, it is in the ground to its jaw. By a trooper's boot the sand stirs and **a wrapped hand comes up**. The lens lifts: they are climbing out everywhere, the four back to back. "...Command?" | 12 | What is happening, with no word of it: normal life, then what broke it |
| 2 | **Bravo's stand.** The four back to back and facing out, each with a gun of their own (Reyes the SCAR, Kane the Machine Gun, Mira the Sniper, Doc the Pump Shotgun), dropping the dead that close round them as they do in a match. "Command, Bravo! Contact, all sides!" The ground shakes; **the T-Rex pulls itself out of the pit** and roars into their lights. Nothing stops for it: the dead keep coming, two of the four turn to it and two keep firing. Hard cut on the roar. | 10 | The stakes, the enemies, the boss as a promise, Bravo as people |
| 3 | **The command deck.** Silence after the roar, then the radio again, small and far. The commander from behind, at the big screen, headset on, hands on the metal desk; four lines of vitals beating, a name on each. **ECHO hovers beside them**, its face on the screen with the commander's: worried, and more scared with each line that goes. Over the radio: shouting, the T-Rex, screams cut short. **One line at a time goes flat and then dark**, SIGNAL LOST stamped red, a hard cut of the sound with each. The last voice: "Commander... anyone..." and static. All four dark, the headset's lamps red. A beat of silence; then **the commander punches the desk**: the metal tears hot round the fist, sparks, bits of it thrown, the picture jumps; the red alarm sweeps down the room from it; ECHO flinches back on its thruster, then its face goes still. The commander takes the headset off and tosses it onto the broken desk. ECHO, unasked and flat: "Your pod is ready." The light runs out of the desk and down the room behind them to a pod, and they straighten and turn to it. | 13.5 | The loss, heard; why it has to be you |
| 4 | **The decision.** Down the bay past the empty racks (empty of troopers: the pods are there), not hurrying, while the station shakes. ECHO says nothing more: it is the station's, and it has done its part. They step in, sit forward on its grips, head down, and look up into the lens. **A title card in the boss intro's style, for them:** their name, big, and "COMMANDER". | 10 | The aura beat (walking past ECHO's raised hand); the player introduced like a boss; the plan, said, so going alone is brave and never foolish |
| 5 | **The drop.** The door slams, the clamps let go, the hatch opens on the planet, the pod falls, ECHO at the hatch growing small above it, and from space **meteors are coming down all over the planet, from every side, the crystals' light running out from each** in the planet's own pixels, the pod falling among them. Then through re-entry fire, speed lines, FOV wide, ECHO's face over it: "Find them, Commander. Bring them home." | 10 | How bad it is, in one picture; the goal, said once |
| 6 | **The landing.** The pod hits in the middle of the dead wandering through Bravo's camp, among the violet crystals, a short run from the pit where Bravo stood; its shockwave kills the whole ring for real and the coins burst toward them. The title slams across: **KILL ALL THE MONSTERS**. Then the rest walk in on it and surround it as they surround a player in a match (never climbing it), fists on the hull, the door still shut, the commander inside in the dark. The Decoy slot lights. | 12 | Straight into play: the first thing the player does is get out |

**The title is how, Bravo is why**: ECHO's one line joins them. The films show no RESCUE BRAVO counter (the user's,
2026-12-15).

**The aura list** (each must survive any cut): calm while everything panics; the one in charge who goes anyway; their
own name on a boss-style card; the monsters flinching from them; walking out of fire; taking Bravo's place in their
stand; the head shaken at five pods and a hand to the chest for one, and a hand on the crystal before leaving, a
promise; never looking back at an
explosion; never a word. Every big shot of the commander stars their own avatar.

**The radio, the juice of shots 2 and 3** (each a beat of its own, never two at once):

- Bravo's lines are short, shouted, over gunfire, with a radio's band and crackle; each trooper one voice of their own,
  so the player hears four people, not one.
- Every voice that goes out is **cut mid-word by the sound itself**: static, then silence. Screams are fear and effort,
  never pain or gore (the audience is young); the cut does the work.
- Each line on the screen goes in three steps: the beat races, goes flat with a flat tone, then the line drops to dark
  with SIGNAL LOST stamped on it and the room's light dips. The commander's shoulders take each one.
- One full beat of silence after the last, before the alarm; and the ECHO's line after it is quieter than all of it.

Rules for the scene:

- The star is the player's real body as loaded (R6, own head, worn looks through `wornLooks`), posed with authored R6
  clips that read on any avatar and any `TClass.BodySize` (`bodyFit`). Test on a blocky default, a tall one, a wide one.
- The commander's gestures are authored R6 clips like the rest (the punch on the desk, the hand on the crystal, the
  head shaken and the hand to the chest); none is a line of text. R6 hands have no fingers (the user's, 2026-12-18): a
  gesture is made with the whole arm, the head and the body, never a finger.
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
floor 1: hits land, flash and shake, the low health look shows). There is no wave count: the HUD's goal is **FIND
BRAVO** until the scan, then the shard; **RESCUE BRAVO 0/4** is first shown on the results, as what comes next.
**Nobody is saved** (section 1). Something new every 5 to 8 s, a kill every second, and every beat ends on a server timer
if the player does not end it first. **No upgrade pod and no event** (the user's, 2026-12-19): the run is scripted, and
nothing of a real run's comes by itself (`RoundService.IsScripted` keeps the pod and every event out).

| Clock | Beat | The player... | Real system it teaches |
| --- | --- | --- | --- |
| 0:00 | **Out of the pod.** Shut in, the hull drummed on, **the HUD's own Decoy card** up over the dark where it always is, lit with its key (the user's, 2026-12-20: the real card, never one drawn for the scene, and it stays: its cooldown is seen running as the scene goes on). The door opens and the Decoy is thrown out of it **far over their heads and off to one side**; every one of them turns and goes for it. **The walk out** behind their backs, filmed from in front of the door over their heads; the pod shuts and lifts off behind the commander, and the camera comes round onto the player's own view with the doll and the crowd on it in the middle of it. **The player has their body back while the doll still stands** (the user's, 2026-12-20: they see it draw the crowd, and nothing touches them meanwhile); a few seconds later it pops and takes every one of them. | throws the Decoy, watches it work | Abilities: a press always does something |
| ~0:20 | **The first guns.** Out of the pod with nothing in their hands (the user's, 2026-12-19), the first weapon, the pistol, is bought from its card, its real button lit where it always is, and **the Foam Cannon's slot comes in** under the Decoy's (untaught). **Six** of the dead climb out, counted on the goal; their Gold buys **the Double Barrel** from the same card (made up if a Decoy was bought meanwhile), and **sixteen more** come to try it on (the user's, 2026-12-20). Those cleared, the scan comes at once. A shot into a crystal throws sparks and leaves no mark: the player can learn that guns do nothing to them before anybody says so. | buys, shoots, buys again | Buying a gun and the next; guns, Gold from kills |
| ~0:55 | **The scan.** As the wave is cleared, ECHO: "Something's in the crystals. Scanning." No goal is written (the user's, 2026-12-20: no FIND BRAVO, no REACH BRAVO). The commander raises the caller, a scripted gesture with no key, and **a shockwave rings out over the whole field**: it throws the dead round them flat (a real event shockwave), and every crystal it crosses flickers. **Four light up from inside**: a trooper in each, in Bravo's kit with their guns up, back to back in their last stand, outlined bright (four Highlights, the user's, 2026-12-20); an edge mark points to them. ECHO: "It's Bravo... inside?" | watches | Nothing to find: the field is open, the scan shows |
| ~1:00 | **They are alive.** Wherever the commander stands (nobody has to walk to Bravo: the user's, 2026-12-20; an edge mark shows where they are), **from inside his crystal, Reyes knocks**, his outline flaring through it with each knock. ECHO: "They're alive! Nothing gets through that crystal." The player is free to shoot it: sparks, not a mark. ECHO: "Guns won't touch it." Nothing is said of the Cannon (the user's, 2026-12-20). | shoots the crystal | Why the mission exists |
| ~1:10 | **The stand.** The four crystals pulse and **the dead climb out of the sand all round them**: the crystals wake them, seen a second time. The commander **takes out the minigun** (MAX MINIGUN: the ladder's top gun, at its best) and **takes Bravo's place**, back to their crystals, as Bravo stood in shot 2. ECHO: "They're coming for them! Hold them off while the Cannon charges." **Under the goal a countdown runs** (ORBITAL CANNON CHARGING 0:30, the user's, 2026-12-20); **the ULT card stays out of sight** (the user's, 2026-12-19: no Cannon before its moment; the meter is full by the end). Nothing is guarded and nothing can be lost: the stand is the player killing with the best gun while the Cannon comes. It ends on a server timer, the meter full by then whatever was killed. | holds the line | The end game, previewed; the ultimate fills from kills |
| ~1:45 | **The T-Rex.** Drawn by the fight, the ground splits; the T-Rex bursts out, his green armor alight, and charges straight at the commander, maw open. He goes under the floor and **bursts out of it right before them**, his snout over them (the user's, 2026-12-20, twice; the ground round them cleared of the dead as it starts), and half way out of the ground **the world slows to a crawl, never to a stop** (the user's, 2026-12-15: in stopped time a moving body looks inhuman; this way they are only faster than everything else), and the caller is already in their hand. Scripted for this moment only. The ultimate slot lights up. | | |
| ~1:50 | **The Orbital Cannon, as a scene.** The press plays it: the commander presses the button of the device in their hand; cut to space, the satellite turning and charging a giant laser, the light gathering in squares (no magic circle, seal or rune: the user's, 2026-12-20); cut back, behind the commander, the T-Rex still coming at a crawl, and the commander's goodbye is a gesture (a salute off the brow), no words; time comes back; the laser lands on the T-Rex. **His green armor shatters** and he falls and **stays down**, the beam burning on and dying away slowly: only the escape's last picture says it is not over (section 4). One shard of the armor bursts out of him and spins out through the last of the slow motion, the camera following it down to the commander's feet, still alight: **the first crystal anything has broken**. ECHO: "It broke! Grab it, Commander. If that breaks, theirs can." | fires the ultimate | The ultimate |
| ~1:55 | **The shard.** It flies out of his armor straight to the commander, who puts a hand up and takes it out of the air, still in the Cannon's scene (the user's, 2026-12-20: nothing to walk to, nothing to pick up). ECHO: "It broke! If that breaks, theirs can." | watches | |
| ~2:00 | **One pod.** ECHO, while the dead are on them (no scene, no answer from the commander: the user's, 2026-12-20): "They can't come with you yet. One pod, coming down." One pod falls; a few seconds to run to it through the smoke, the crowd thrown flat round the laser's crater, and **hold EXTRACT at its door**: the prompt every real run's extraction uses (section 4b), taught here once. The door closes on them. | runs, holds EXTRACT | Extraction |
| ~2:05 | **Escape** (section 4) | watches (hold to skip) | |

Teach each pattern once: one ability prompt (Decoy), one ultimate prompt, one EXTRACT prompt. Foam Cannon is in the hotbar, untaught. The
slow motion's prompt keeps Ballarc's section 4.4 fallback ladder: bigger at 4 s, any shoulder or trigger on a pad at
8 s, fired for them at 12 s. The Decoy prompt in the pod has the same ladder.

The scan, the shard and the one pod add no pattern: the scan is the commander's gesture on the beat, the shard flies
to their hand, and the pod is the EXTRACT already taught. The troopers in the crystals are client copies in
Bravo's kit (`Client/Utils/bravoSquad`, the kit uploaded 2026-12-20) holding their guns as a character does: the four
crystals stay solid (not a little clear: the user's, 2026-12-20) and light from within as the scan reaches them,
and each body is outlined by a Highlight, seen through its crystal (the user's, 2026-12-20: four over the crowd's 255; the tutorial's crowd is
never near its cap).

---

## 3b. The rescue: the first map's goal and ending (real runs)

On the dig, the story's mission is **bring Bravo home** (PlanMissions.md section 2, Rescue Bravo, which has its rules):
what the tutorial could not do. Since 2026-12-16 it is one of the missions a run can be: the pods come once it is done.

- **The four are where the tutorial's scan found them**, back to back in their crystals by the pit, among the field's
  others, marked from the landing (nobody searches). Each run starts with all four shut in: nothing of a rescue is
  saved half done.
- **Their crystals open only to the breaker** the lab made from the tutorial's shard: crystal rounds would hurt the
  trooper inside, as the Cannon would. The breaker is charged by what the waves bring (PlanMissions.md's pieces of the
  key), so it keeps the missions' rules: progress from kills, never a timer, never failed.
- **A trooper freed stays and fights beside the squad** (PlanMissions.md, 2026-12-16), so each one makes the waves
  easier. Their vitals come back on the HUD one by one as they come out, the lines the intro saw go dark.
- **All four out, then the pods: the map is finished.** A pod falls for each player and each trooper, and Bravo's four
  fly beside the squad's as they climb, a salute through a window: the run's win, with its own results screen (MAP
  CLEARED and the time).
- **For speedrunners**: the time from the landing to the last trooper out is the run's number, kept on a board of its
  own (fastest full rescue, solo and squad).
- **What it gives the player for good**: the first time they bring all four home, Bravo's mark as a look to wear and a
  line on their profile.

This is a design note for after the tutorial; its numbers (the breaker's charge, timing, pay) are set with the map.

---

## 4. Escape cinematic (about 25 s, hold to skip)

A scene of its own (a real run's extraction is the pods' lift-off of section 4b, without the climb's scenes):

1. **Lift-off.** One pod: its boosters fire under it, a pillar of fire and smoke, the crater's rock thrown out, the crowd
   flattened in a ring. It climbs out of the canyon, the horde still coming across the sand, the T-Rex down where the
   beam left him, the four crystals growing small below.
2. **Up through the sky** into the dark, the fire on the pod going out, the planet turning below.
3. **Inside the pod**, quiet at last: the commander alone at its small window, **the green shard in their hand**, its
   light on their face, looking down at the planet, melancholic. The crystals' light is all over the planet under them
   by now. On the pod's screen, ECHO, sad and set: **"We'll go back for them."** The commander does not answer; a slow nod at the
   window, the shard turned once in the hand. Now the player knows the mission, and holds what it needs.
4. **The dig again**, nobody there but the wind. The four crystals among the others, and **a knock from inside one**,
   its light shivering. Then the T-Rex where he fell: **green crystal growing back over his broken armor**, the light
   in the pit beats once, and **his eye lights**, as it did in the intro (the user's, 2026-12-15). Cut to black.
5. Results, framed as a win, never a death screen: **BRAVO FOUND, all four alive** (their four names), **CRYSTAL
   SAMPLE**. No Gems: the tutorial gives nothing to keep, no Gems, XP, shards or anything else (the user's,
   2026-12-20; `unsavedRun`). Then, as what comes next, **RESCUE BRAVO 0/4**.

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

ECHO's face on the same card, bottom centre, two lines at most, one lit target at a time:

1. **A free first thing** (proposal: the second ladder gun, or Gems enough to buy it), taken through the real screen.
2. **PLAY**, lit, with Bravo's four still down there on it. The card's line ties the trip to it: "The lab's
   working on your crystal, Commander." (The first mission's card says what came of it: PlanMissions.md section 2.)

Daily rewards, missions, the shop and the Index are not taught in the first session.

---

## 6. What exists and what is new

**Exists:** scene cameras (`cameraPath`, `clearView`), `CutsceneService` holding the match and its hold-to-skip vote,
the boss intro and its title card (`BossIntroController`), the T-Rex fight, the extraction scene and the aircraft
(to be retired, section 4b), the rest after each boss and its picks (`RestService`),
slow motion (`TimeService.SlowMotion`), the Pilot as a
speaker (to become ECHO), the run's events and their edge marks, `TProfile.Tutorial.Step` (saved, read by nothing), the lobby's
JoinData token for the teleport.

**New:**

| Piece | Kind |
| --- | --- |
| The tutorial flag on the run (from the JoinData message), health floor, no leaderboard or mission credit | Server |
| A tutorial run driver: beat clock, scripted spawns (no waves), the Decoy in the pod, the first weapon and the first wave, the scan and the stand, the max gun, the T-Rex's charge and the slow motion, the meter fill, the shard, the one pod, the run's end | Server, one run's lifetime |
| The Orbital Cannon's tutorial scene (the device, the satellite charging, the gesture, the laser on a T-Rex that lives, his armor shattering and the shard thrown out) and the escape cinematic (lift-off, the climb, the pod's window, the knock and the armor growing back) | Client |
| The pods' arrival and in-world extraction (section 4b): a pod a player, the EXTRACT and SEND IT BACK prompts, the ring of lights as the rest's timer, the lift-off scene; the aircraft out of runs | Server and client |
| The rescue as an event kind (section 3b): spots, the call, the prompt, the rescue pod, the pay, the map's win and its time | Server and client |
| The crystal field: the dig's violet crystals (placed, rooted, unbreakable to the tutorial's guns), Bravo's four in theirs, the scan's shockwave and the four turning half clear, Reyes's knock | Server and client |
| The new player's first lobby join sends them straight to the tutorial (no menu before the fun) | Lobby server |
| The intro scene: shots, events, the player's body and clips, the radio and its subtitles, the title card, the landing ring | Client |
| The guide card with ECHO's face, the spotlight (dim, one lit target, key on the target) | Client UI, shared with the lobby |
| Made: the commander's headset (Models.md 105), the pod (100), Bravo's kit (`Equipment/blocky/make_bravo.py`), the satellite and the caller (103), the planet (`Assets/models/Lobby/Planet`), the meteor and its crystals (78, 79; the story's are several times the run's size; to make: the green crystal and the T-Rex's green shard). The station (command deck and drop bay as one room, 2026-12-17: Maps.md section 19), and the intro's shots 3 to 6 in the game (2026-12-17: the station's scene, the fall through space under the meteors, the landing on the map with a real ring of the dead; the console's `tutorial on`, Architecture.md "The tutorial's intro"). To make: the crystals' light over the planet, the dig site (the first map, which shots 1, 2 and the landing are filmed on) | Models, map |
| R6 clips: the commander at the console, the punch on the desk, the headset off, the walk to the pod, sit calm, look up, the Decoy thrown from the door, the walk out, the draw, the caller raised for the scan, the hand on the crystal, the minigun drawn, the device, the salute, the head shaken and the hand to the chest, the run back, getting into and out of the pod, sat in it, the shard turned in the hand at the window; the troopers' fight, their poses in the crystals, Reyes's knock | Animations |
| ECHO: its sheet of pixel faces (eight moods, blinks, the mouth), drawn on the robot's head, the station's screens, the pod's screen and the guide card; the robot (PlanMonetization.md section 8's model) in the station, with clips of its own for shots 3 to 5 (beside the commander at the screen, the flinch, the hand out in the bay, moving aside, opening the pod's door, at the hatch); checked under the station's ceiling and down the bay's aisle (pillars 18 studs apart). The station's scene is built (`StationController`): the robot joins it once its model is made | Models, animations, client |
| The scenes' sounds, and the voices (four troopers; ECHO's machine voice and its moods; the commander has none) | Listening round, a voice round |

---

## 7. Analytics

Log each step when it is done, named for the action: `SentToTutorial`, `ArrivedInTutorial`, `IntroDone`,
`DecoyUsed`, `BravoFound`, `BossArrived`, `UltimateUsed`, `ShardTaken`, `EscapeDone`, `SentToLobby`, `ArrivedInLobby`,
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
| 4 | The crystal field, the scan and the stand; the finale: the T-Rex's charge, the slow motion, the Orbital Cannon scene, the escape cinematic |
| 5 | The lobby step and the first-join teleport |
| 6 | The intro cinematic: the dig, the command deck, the bay, pod, clips, the radio, title card, sounds (filmed in ror first) |
| 7 | The rescue in real runs on the dig (section 3b), the map's win, the speedrun board |

Each phase is checked on touch, pad and keyboard, and reported as linted, played or reasoned only.

---

## 9. Open decisions

Decided: what is happening (the meteor on the dig, its crystals waking the dead; 2026-12-15), ECHO, the station's AI, as its voice and the trader robot as its body (2026-12-18), the T-Rex as the boss (stunned by the Orbital Cannon, never killed in the
tutorial), the dig as the first map, the player as the commander who never speaks, four troopers in Bravo and their
rescue as the map's goal, the tutorial as one story with no wave count, the escape by the pod, the map of the planet
in a plan of its own (PlanMissions.md); the pod in place of the aircraft, one a player, extracting by getting in and refusing by leaving it
(section 4b); the story of 2026-12-18 (section 1): the tutorial finds Bravo shut in crystal and saves nobody, the green crystal in the T-Rex and the shard from his armor, crystal rounds and the breaker made from it, one pod home.

1. **The card's word:** "COMMANDER" (proposed) or the squad's call sign for the player.
2. **Bravo's four:** their names and the mark each one wears; which one knocks (Reyes in the films).
3. **The voices:** generated takes or recorded actors, in a voice round.
4. **The troopers once freed in real runs:** decided, they fight beside the squad until the end (PlanMissions.md
   section 2, 2026-12-16).
5. **The lobby's free first thing.**
6. Later, optional: the drop as a cosmetic **entrance** for real runs.
7. **The AI's name:** ECHO (proposed).
8. Later, optional: **ECHO in the lobby** (if the lobby is the station), floating by the tutorial's last step and
   pointing the player to PLAY.
