# Sound design

These rules come from the user's listening reviews, not from a liking for any pack. The aim is feedback that matches
the action, its material, its size and its importance. An asset that loads and a loudness number that matches do not
show that a sound feels right: only the user's ear does.

Sections 1 to 7 came from Ballarc (Last Wave, `../Ballarc`) on 2026-11-20. Their rules hold here; their examples are
Last Wave's weapons, and their tools (`Assets/Sounds/manifest.json`, `balance.py`, `Feedback.model.json`, Tripwire,
`PlayWorldCue`, `uiSound`, `pitchChain`) exist only in `../Ballarc`. This game's bank, tools and every round played
here are section 8. Each review in `Assets/sounds/Review/<Name>/` has a README with every candidate, its sources, the
user's words, the picks and the levels: that is where a shipped cue's source is recorded. This file keeps the rules.

## 1. Keep the identity the user has already chosen

- Adding coverage never replaces an attack's existing voice. The user caught replacements of original shots twice.
  A volley sounds special because many original shots overlap: never debounce them or put a jingle over them.
- "The others are good" means keep those choices. Never restart a whole redesign after one criticism. A set approved
  for one look can be reopened when its effects change (the user's call, not ours).
- Filling a silent action and strengthening an existing one are different tasks: add a deliberate layer or a stronger
  version of its own timbre, never a different base sound.
- A muted template (Volume 0) is a placeholder, not proof that the action has audio.

## 2. Match the physical action; avoid unrelated music and comedy

| Context | Good starting point | What failed |
| --- | --- | --- |
| Dash / recoil movement | Fast air displacement, pressure rush, short whoosh | A jump boing, a rising note run |
| Sustained ground slide | Continuous friction loop, short fade, follows speed | A repeated impact, a jingle, looping while still or airborne |
| Teleport / blink | Short wind / force displacement | Dizzy-spin cartoon flourish |
| Something planted in the ground | Ground / stone strike, then low pressure | Collectible stingers, a tune, bubbly power-up |
| Support pulse / buff | Brief low force pulse, nonmusical | A melody, an alert, an unrelated electrical buzz |
| Heavy ground attack | Dense low/mid impact, short debris / rumble tail | A small tap, a thin high pop |
| Weapon ready / mode change | Cocking, chambering, a catch, a taut string, a click | Power-up jingle, long synthetic scan |
| Objective taking damage | Impact fitting what is actually drawn | An error beep |
| Coins, score, rewards, confirmations | Readable ticks, small pitch rises, short positive / negative cues | Applying the combat "no tunes" rule to rewards |

A folder named Retro, Positive or Weird is no evidence a file suits the action: pick by material and envelope first.
Beeps and alarms only for a real warning or UI. No cartoon wobble, chirps, boings or electrical crackle in combat.

## 3. Power has a hierarchy

An ultimate must feel bigger than a normal attack. Weight comes from a fast transient, a dense low/mid body and a
controlled tail; lowering pitch or lengthening alone is not enough. Keep enough midrange attack to read beside the
normal shots.

- An ultimate's version of a move is deeper and heavier than the basic one (an ultimate step reused the basic step at
  0.72 speed and 3 dB louder; the rejected first version was higher than the ordinary step).
- A giant release is a massive initial boom, then silence while the effect continues: not a quiet pop, a funny chirp,
  or a sound held for the whole effect. When the effect grew into a held ray the user asked for more power and a "death
  ray" voice: a deep boom with a laser beam layered over it, the beam fading while the ray is visibly held.
- A second layer for a ground blast is a fast hit with midrange, not more boom (the release already has it).
- A long visual is not permission for a long sound. Loop only a truly sustained action or a charge that gains from it.
- Frequent echoes sit under their parent attack. Power differences come from timbre and gain together.

### Loudness: where a new cue belongs

In-game dB here is the loudest 100 ms window after a 10 kHz low-pass and K weighting, times template Volume and any
call-site scale. World cues are measured in mono. Roles, set by ear in Last Wave (2026-11-02); this game's targets sit
2 dB under these (section 8):

| Role | In game | Examples there |
| --- | --- | --- |
| Personal reward, box reveal | -4 to -6 | health / shield gain -4 |
| Strong release, ultimate | -3.75 to -10 | the death ray -3.75, nuke -8.8 |
| Basic weapon shot | -6 to -11 | shotgun -6, revolver -10.4 |
| Ultimate / ability ready | -6 / -8 | ultimate above ability |
| Ability or one-off world cue | about -12 | most of the bank |
| UI confirmation, order event | -10 to -11 | |
| Frequent stream (many a second) | -11 to -15.5 | enemy hit -11, counter ticks -14 (here -19: "too soundy"), death -15.5 |
| Echo, hover, subtle | -17 to -20 | hover -20 |

- A frequent stream sits under a one-off of the same weight, because many overlap. An enemy hit at -8.7 and death at
  -13 were "a little loud"; earlier passes far quieter were too quiet.
- **Measure what is heard.** Energy above 10 kHz counted as loudness made an inaudible cue (81% over 10 kHz) read on
  target. Check a clip's share over 10 kHz, and compare against a sound the user knows at its real Volume.
- **Stereo world cues are mono in game**: summing channels read them 3 dB hot.
- **No -3 dB peak cap**: it held cues under target. Roblox Volume goes to 10.
- **A loudness number is not a listening check.** Say when a volume was only measured.
- **A long tail at the right number is louder.** Clips near full level for 300-860 ms measured like short hits and
  sounded far louder ("too loud"). The body level is the 100 ms window or the 400 ms window + 2.5 dB, whichever is
  louder (this game's `Review/Pistol/levels.py` does the same).
- **Cues played at one moment are levelled as one sound**: two layers each on target sum ~3 dB over it. Level the
  group to its role and let each layer's own target set only the balance.
- **A per-strike or per-step cue is a frequent stream even inside an ultimate.**

### Aura and Fragmentation: audible versions

A 0.2-0.4 s retro blip measured on target and still disappeared beside a longer, fuller explosion: **a short blip at
the right number is still too small for an ability.** Other lessons from the round:

- A single take of a blast wore thin over many casts: roll one of several takes per play.
- Reversed whooshes and time-warp casts read as whooshes, not a pull; a conjure charge reads as a pull.
- Energy blasts were "too cartoonish"; a sword-like powerful impact read as a sword hit.
- A composite asked for ("the blast of X and the tail of Y") is one authored file built by a script beside it.

### Boots Fault Line

- **A dash sound must be as fast as the dash** (0.25 s): every slower dash was rejected; the pick's body ends by 0.31 s.
- A set approved for an earlier look did not fit new pixel effects: reopened and replaced as a set.
- A take with a late onset fires "after the effect": regions fix it (section 4, "Measure every take's onset").

### Yo-Yo

- **An effect module plays the beats it draws** (the apex, a clack 0.15 s after the cast, a landing, every damage
  tick's pulse), so sound lands on the beat; those beats run on game time and pause with it.
- **A merged pick is a layer group, previewed as it ships**: render the merge at its shipped volumes so the user hears
  the merge, not the two halves.
- **Read an ambiguous merge back** ("A for the first part and merge it with B for the then"), and record which reading
  shipped.
- **One upload per file**: a file used by two cues is uploaded once and its id reused.
- Wire only the pick; a placeholder borrowed from another cue is better than an unheard new sound.

### Greatshield

- **Time a moment to the animation, not the button.** "Doesn't sound anything like what the player does in the
  animation": read the clip's keyframes (`KeyframeSequenceProvider:GetKeyframeSequenceAsync`, the pose per keyframe)
  and lay each layer on its beat (grab, plant, ram), baked into one file so one cue keeps the beats.
- **A whoosh placed to peak on a beat keeps its lead-in**: a late-hit trim moved its peak off the plant.
- **Pin down which thing before wiring a hit sound.** "The same sounds for the hits when enemies hit the shield" was
  said about the dome and first shipped on every hit the player soaked. Read a request in the line it was said in.
- **The user asked for bass impacts** for a chomp, a bite and a slam after punchy midrange snaps: weight was the ask.
- **New sounds asked for in an effects review still get a listening round first**: "You should had made me a round3
  ... not add them right away". Render candidates (the obvious pick among them, the user's named files copied
  unchanged) and wire only the pick.
- **A file that starts late is silent where the motion starts**: a swing inaudible before 0.355 s left the grab
  silent. A grab layer fills it; a PlaybackRegion moves the rest sooner without a new upload.
- **Ship a pick at the level it was previewed at**: a new layer in an approved group must not pull the approved
  layers down, and moving a layer in time changes the group's sum.
- **A source too quiet for Volume 10 gets a gain-only copy** raised to a -1 dBFS peak.
- **Grass under a step, not stone**: hard steps with dirt landings "sounds like concrete". (This game's floors are
  plastic bricks: section 8, "Bullet impacts".)
- **A merge offered is not a merge taken**: keep the unmerged pick in the comparison.
- **A review script never reads the live bank**: re-run after the picks shipped, it rewrote the files the user had
  heard. Pin the bank as heard.

### Mortar Hat

- **A chain is heard as a run**: many blasts within a few frames stack into one wall. Queue each pop at least 0.075 s
  after the last, a little higher and quieter each time, capped (ten). Use it for any burst of identical hits.
- **A landing sound starts on its hit**: "the sound has some silence on the start". Bake a layered impact from each
  layer's hit, not the file's start.
- **Many projectiles on one frame each need their own voice**: a 35 ms merge let one of six launches through. Pool them
  as a run (gap 0.045 s, each a little quieter, pitch within 6%).
- **Moderation can reject a take**: check every upload before calling a cue shipped; drop a rejected take.

### Shotgun

- **A layer 6 dB under the loudest shot is not heard.** "The shotgun sound is louder than them": a cue on the same frame
  as a shot, or right after it, is levelled against the shot, not the role table alone.
- **A pass-by peaks late; the action is over by then.** Measure a cue in the window its action lasts, not only whole.
- **A low-end peak holds a cue under its target** when a peak ceiling applies: give that cue alone a higher ceiling and
  check it was not peak-limited.
- An owned loop pauses with the game's time scale (read the scale passed to the handler, not a paused flag set later).

### Layered cues and alternate takes (how Guns N Goblins does it)

GnG's FMOD bank builds each big sound from layers, and a frequent layer rolls one take per play (its fireball explosion
is one of five Gamemaster fireball blasts over one of three grenade explosions; large explosions stack two to five
sounds). `../Ballarc/Assets/Sounds/Review/gng_bank_layers.py [regex]` prints any GnG event's layers and takes. Here a
folder of Sounds is a bag of takes (section 8) and a second layer is a second cue played at the same moment.
GnG's own samples (the library's `Maybe/` folder) are extracted game assets: never shipped.

**A PlaybackRegion end is a hard cut.** Tails cut at -30 or -35 dB "cut off at the final without fall off". Let a
one-shot decay to its file's end; a region only skips a lead-in.

### Running a listening review

- Give each moment 3-5 candidates, chosen by envelope and spectrum first (where the peak falls, the share at
  150 Hz-2 kHz), then by name. Include the current cue at its shipped level and any reference the user named.
- Level every candidate by the body metric, layers summed first, rendered as it would ship (region, speed, level),
  with ONE shared gain across all previews and rounds so a later round compares with an earlier one.
- To judge repetition, render a sequence of casts that rolls the takes as the game would.
- Keep each round in `roundN/`, the picks and the reasons in the user's words in the README: they pick the next
  round's candidates.
- A cue voicing something that moves is judged on a video of the move with the cue laid on, from the first round, on the
  review page: section 8, "How a new sound is made here", which is the order to work in for any sound.
- A helper imported by another round is loaded by path (`importlib.util.spec_from_file_location`), never by a module
  name two scripts share.
- Downmix stereo with `pan=mono|c0=0.5*c0+0.5*c1`: FFmpeg's `-ac 1` reads correlated stereo 3 dB hot.

### Editing the bank by script

- Rewrite a JSON or text bank in its own format (indent, order, trailing newline), or the whole file shows as changed.
  Diff before moving on. (This game's `Sounds.txt` is not sorted: never sort it.)
- Moving a cue to a new file resets its speed and region unless the new file needs them.

### Win box reveal: keep the original sounds

A full set of retro replacements for a reward reveal was wired, played and rejected as "worse than before", then
reverted. If a moment in an approved set is silent, find why the existing sound does not play before replacing it.

### Lobby reuse and review boundary

- Reusing an existing game sound needs the user's say; copying a file is not approval. New, unfamiliar candidates get
  a listening round first.
- A sound missing in one place is restored from the same asset, not replaced.
- Compare source hashes before deciding a candidate needs an upload.
- A confirmation plays on the server's success, never on an unconfirmed click; initial loads, syncs, cancelled payments
  and other tabs stay silent.
- **A UI cue never borrows a weapon's cue**: a shop carousel played a weapon's whoosh, and replacing the weapon's
  sound changed the shop. Give it its own cue on the same upload.

## 4. Timing comes from the action, not the button

- Pin down which event the user means before wiring ("health increase" meant the max going up, not regen ticks).
- Play on the visual or authoritative moment: contact, the fired shell, a landing, a raise, a confirmed claim.
- Ability callbacks may run on start and on stop: check the active flag, play a release only in its branch, never
  double a cast on stop. A second press of a two-press move plays no second launch.
- Gate sounds behind a valid action, model and root: a missing target or rejected claim stays silent.
- Snapshot a projectile's payload at spawn: it can land after its buff ends.
- A shell spawned beyond the cue's range plays its warning over the landing site, not at the inaudible spawn.
- An ultimate's start must have a fast attack: a slow power-on swell lagged the reaction.
- A file with silence or wind-up takes a PlaybackRegion to align its hit; never delay the action or edit the raw WAV.
- **Measure every take's onset, not only the first.** Takes of one family are not cut alike (one hit at 3 ms, five
  swelled quietly for 130-145 ms), and "some steps" fired after the effect. Report each take's time to -10 dB under its
  own peak (5 ms RMS window); takes of a cue land within ~25 ms of each other. Start a region at the last point still
  24 dB under the peak, a few ms before the hit (a cut into loud material clicks).
- Owned sounds (a charge, a held shot) are destroyed on cancel, recast, death, missing root, weapon removal, completion
  or error; check cancellation again after every yield, and pause with the entity's time.

### Ground slide: intentionally silent

The user's final word: "Leave it silent." What failed, in case it is reopened: a one-shot cropped to a loop (matching
end samples is not a seamless loop), a custom crossfade (the user wants an authored loop from a library, never a
reworked one-shot), and a rock-door loop ("an engine or stone drill": the floor is soft ground). A loop is checked
over several wraps at real playback rates, by ear last.

## 5. Choose, import and mix reproducibly

1. Read the owning code and existing sounds before choosing: every attack and ability, their impacts and releases.
   Never invent triggers for an empty placeholder.
2. Search the library (`/mnt/HDD/Assets/Sounds`) and copy unchanged files into `Assets/`. Stock sounds are the default;
   generated audio is not required. The user listens from those files, not from chat.
3. Reuse an uploaded asset with new settings before uploading again. A fresh upload is silent until moderation
   approves it: say so if the user tests before then.
4. Before replacing a shipped cue, keep the old file and its entry under `Assets/sounds/Revisions/`. Rejected
   alternatives stay out of the bank: they are history, not fallbacks.
5. Update the bank's entry and the built model together; keep the bus, Volume, PlaybackSpeed and regions.
6. Every Sound has a bus: Effects for world and combat, UI for menus, counters and announcements, Music for music.
7. A running client keeps the pools it cloned: restart the test before judging a change. Compare in the game against
   the weapon, pickup and UI cues around it, solo and in a burst: body, transient, masking, cadence, fatigue.

`Volume` is an amplitude multiplier, not a loudness unit; the bus, call-site scale and distance all change what is
heard. A probe's sampled RMS is another metric, not the offline in-game dB. Numbers and file names cannot certify that
a sound is satisfying, non-goofy or as loud as its neighbour to a listener.

## 6. Playback, performance and positive feedback

- Positional one-shots come from a small cached pool of voices per cue with a short merge gap for identical cues (here
  `SoundsCore`, 35 ms `MERGE_SECONDS`). The merge drops a second play of a new layer on the same frame: many at once go
  through a run (section 3, "Mortar Hat").
- Keep an original pool where its cadence is part of the sound.
- `Sound:Play()` restarts a busy voice: grow a pool only when a test shows a real tail cut.
- `PlayOnRemove` stays off on active voices, so destroying one never plays it.
- A UI tick needs a readable length: a 49 ms tick was inaudible; a 131 ms blip read.
- End-of-run stats play once for the local screen, ticks with a minimum gap (75 ms); closing a screen stops new ticks
  and never leaves a backlog to play later.
- A pitch chain suits pickups and counters, not combat ultimates. (Last Wave's was +0.01 a step, capped near 1.14, which
  is hardly heard; this game's climbs are in section 8.)
- Same-frame pickups are batched. Claims play after the server's success.

### Style meter: its own cues

**A reward screen's voice is reserved for that reward.** A style meter borrowing the win box's chest sounds was
rejected: "that makes the actual things that come out of the chest have less value". A fighting-game smack says
"style" where a coin says "money", so the game's real coins keep their meaning. A meter's frequent pair (a line, a
score landing) stays under the enemy hit.

## 7. Verify the thing that changed

- Run StyLua and Selene; compile large changed modules. Build both places and check the serialized ids, buses, Volume,
  speed and regions (a binary `.rbxl` compresses strings: grep an `.rbxlx`).
- In Studio check that the asset loads, not just its id, on the template and on pooled clones. Check start, stop, a
  repeat press, a missing model, expiry, cancellation and cleanup.
- A probe uses the game's own require paths (Architecture.md, "Studio, playtests and probes"). One that wraps two play functions
  where one calls the other logs every play twice: wrap the inner one.
- Time with `os.clock()`, never a guessed frame rate. Never walk the DataModel every frame or change saved data for a
  presentation test.
- Report exactly what passed: source checks, builds, a probe's playback, or listening. The user's approval of a timbre
  is separate from a passed check.

### Lessons from the Death Line release

- **Check the spectrum before trusting "weight".** A shot 97% under 150 Hz measured loud and felt heavy but had nothing
  to say what it was. A ray's release needs a midrange layer (beams 55-70% at 150 Hz-2 kHz) over the low hit.
- **Render candidates as the combination they would ship as**, with one shared gain: limiting each preview on its own
  made the current shot read 3 dB louder.
- **A user-asked composite is a new authored file built by a script beside it**, its sources unchanged beside it, the
  old file in `Revisions/`, the fade baked in.
- If a choice is rejected, keep the old file, record why it failed, and change the rule where it lives so the next
  session does not repeat it.

## 8. Kill All The Monsters

### How a new sound is made here: start here, whatever it is

Worked out over the mummies' eight rounds (`Review/Mummies/`, 2026-12-14 to 16: 10 enemies, 57 cues, 212 files). Each
round was sent back for a reason that could have been known in round 1: these, in the user's words.

| What came back | The cause | So, from round 1 |
| --- | --- | --- |
| "goes for a lot more than the actual going out of the ground" | Cut to the clip's length | Cut to what is seen (2, 3) |
| "I'm hearing the sound of something that I'm not seeing" | Layers laid to fill the time | Silence while it waits (3) |
| "I don't hear anything of what he is doing" | A move left silent | A sound for every move seen (3) |
| "for one big enemy there shouldn't be like a deeper rise?" | One recording for every size | Size is weight and material (5) |
| "its like ceramic ... the land is sand" | The floor's sound over the body's | Its material leads (4) |
| "you made them play two times at almost the same time" | One recording landing on itself | Once a cue (7) |
| "it will sound a LOT different" | Two series of recordings in one variant | One series a variant (6) |
| "its too acute", "too acute for how big he is" | High clicks and whooshes | Measure the pitch first (9) |
| "The slam ... is underwhelming" | A landing at -12, 0.45 s long | A blow at a blow's level and length (10) |
| "doesn't have a sound for the slam" | The preview stopped at the blow | Film past it, with the game's own sounds (11) |
| "those same step sounds are all over the place in other parts" | One helper (a tick on a palm) made three bodies' steps and filled 100 other takes | A foot, a click, a stone and a crack of its own for each body; a foot is heard only where one lands; count what two share before showing (`Review/Infested/cave_round2.py --shared`) |
| "you forgot to give me the leather wings option" | A material offered in one move only | Each version in every move (8) |
| "why most of them sound like muffled or like underwater?" (the Animal Box, 63 moments) | A low pass at 1.3 to 3.4 kHz on every layer, to keep small sounds soft | No `low=` on a layer: soft is level, length and the recording chosen. `Review/Shared/bright.py` before showing: over 4 kHz the game's sounds hold -10 to -17 dB, that round held -37 |
| "this is a long sword and sounds like a knife" (Knight Sword); "I'm impacting with a metal plate" (Mace) | The pack's SHORT swings, a layer pitched 4 semitones up; bullets on heavy metal, energy at 1 to 4 kHz that rings | A big weapon's size is its low air and its length: the LONG swings, never pitched up. A heavy blow leads with a thud (`Impact_Powerful`), no metal in it |
| "the leather sounds like rubber" (the Mace's grip) | A leather couch stretched, slowed 4 semitones, for a hand on a handle | A grip or a strain is ROPE, and a DEEP one: the old ropes (2.7 to 4.5 kHz) came back as "too acute". `rope_med_fast_single_rub_scrape_pull_over_wood` is at 0.3 to 0.6 kHz as recorded; measure the stretch that is used |

**The order.**

1. **Read what the game does**, not its film: the animation's function says in words what each move is (a roar, a knock,
   a shake stayed silent for four rounds), its data file says when (`Delay`, `LeaveShare`, `ThrowShare`), and the
   code that starts it says how. **Find what already plays there**: a warned blow lands with the crowd's `Slam` until it names its own
   (`BlowSound`), and the Falcon's and the Priest's landings would have been heard twice.
2. **Measure the motion** (`motion.py <type> <clip>`: each piece's height and speed) and look at a sheet of its frames.
3. **Write a score, then choose sounds for it** (`make_round6.moments`): a `hit` on the frame something lands, a `move`
   swelling and dying over the frames it moves, a `turn` for one that comes in beats, a `cry` with the frame it is
   loudest by. Every sound answers "what do I see there?". Nothing while it waits; no two moves in a row the same kind
   of sound.
4. **The thing's own material leads, the floor is under it.** Say what it is made of and give it that: clay knocks and
   rings, stone lands as stone, a wing beats on its downstroke. A thing named for an object (a sarcophagus) has that
   object loudest: 4 dB under the rest it "don't sounds enough", 3 to 4 over it was picked.
5. **Size is weight and material, never a filter.** Big: slower, a low hit under it, 0.6 to 0.85 of its speed. Small:
   the same sound at its own speed with less weight; sped 1.2x with a 400 Hz high pass it was "weak, like gravel".
6. **A variant is one series of recordings** (`footstep_sand_land_01` to `_04`) in every job. Another series is another
   variant to pick. Names lie: a series of growls ran from 150 to 2,400 Hz, so take those nearest each other in pitch
   (`make_round6.ranked`), and one recording comes under two names (`copies.correlation` over 0.75).
7. **No recording twice in a cue**, and things landing within 0.15 s are one sound, the biggest.
8. **Offer two or three versions a moment, each a different idea with a name** ("the floor breaking under it", "a boom
   that rolls away"), never one idea at three levels. An idea goes into every move of its thing. A moment sent back gets
   four or five other kinds. Where the game is silent today, "none, as today" is one of them; where it plays something,
   that is.
9. **Measure every candidate before it is offered** (`features.py`: length, separate hits, pitch centre, shares). What
   is all under 60 Hz is not heard on a phone.
10. **Level and length by what it is** ("Loudness"): a groan -18, a wind-up -15, a blow landing -9.5 and over a second
    long, a step of something big -15, a wing beat -20, a death -15 and then the 0.6 the game plays it at.
11. **Show it on the page from round 1**, on its film, with the game's own sounds and every earlier pick playing round
    it.
12. **Ship what was reviewed**: a cue's parts baked into one file, at its level (below).

**The page** (`review7.py` from `review_moments.html`; `test_page7.mjs` drives it in Chrome): one HTML file. A thing at
a time; its moments, each with its versions' takes to play on the film and a Pick; the whole film with the picks; every
recording alone with "Don't like"; "Copy my list". The user asked for each part of it and answers with its list, so keep
them all. **A recording keeps its number for good** (`numbers.json`, carried from round to round): the user answers in
numbers, and a name they give may go with another's number (they wrote "Whip whoosh 4 (874)"; 4 was 871), so check both.
A later round's page holds only what is open and what was changed as asked.

**To make one for something new**, copy these five from `Review/Mummies/` and replace what they say about mummies:
`film.py` (or any film with a `.json` of `{cue, at, seconds}`: ror's `events.json` will do), `make_round6.py` (`POOLS`,
the series by name; `moments`, the scores; `GUESS`), `review7.py` (`ORDER`, `WITH`, `REPLACED`, `LEAD`, `TEXT`),
`ship_voices.py` (`FOLDERS`, `CUES`, `BLOWS`) and `film_voices.py` (the last film, off the shipped files, each held
against its review).

**Reading the answer.** A moment they leave out of their list is still open, not accepted: ask for it again. "Try
getting the first of f, the second of h and d" is a mix to build, sent back with only its balance to choose. A barred
recording inside a picked take is played by another of its series in the same place (`make_round7.SWAPS`): drawing the
take again changes everything else in it. Apply a complaint to every cue that has the recording.

**What was picked**, for a first guess: each move heard over landings alone; breaths and low growls over groans, dry
ghostly breaths and snarls; a deep roar over a guttural one; a cry with the body's move under it over the cry alone;
stone over wood, leather over feathers, soft paws over claws; linen over rope; a boom that rolls on over a hard short
hit; rocks breaking loose after a giant's blow; shadowy, raw low magic over sparkle, fire and wind. Whooshes kept: 480
to 650 Hz.

**Shipping.**

1. `ship_voices.py copy`, then `python3 tools/sounds/upload.py $(python3 .../ship_voices.py new)` in the background
   (about ten files a minute), then `ship_voices.py lines` into `Sounds.txt` and `build.luau`. **A changed file takes a
   new name**: audio takes no new version. `late_swell.py` on the folder first.
2. **One wind-up is one file**: a cry and the move under it start together, and a body makes one sound at a time.
3. **The bank's place picks its bus**: under `Enemies/<Type>` it is the crowd's, under `Enemies/Attacks` a blow's
   (Focus).
4. **Fetch it where it is heard**: the Game place takes all of `Enemies`; the lobby only the bodies it shows
   (`warmAssets`).
5. **Check with no engine**: the lune tests, `compile.luau` (`EnemiesController` is at the 200-local limit: one line put
   it over, and the whole controller stops loading), every name in the data against the bank, and each upload's
   moderation.
6. **Then in a match**: a server script that spawns each thing and a client one that prints every Sound starting under
   `Workspace.Terrain` (name, `IsLoaded`, bus). A film says nothing about the code.

### One thing happening, one sound (`Review/Shared/`, shipped in nine rounds)

The user, 2026-12-17, on 104 moments of 14 screens each with sounds of its own: "there are a lot of sounds that should
use the same sound, like something good being stamped, we don't need to have like 100k sounds for the exact same thing
that is happening, that would just leave incoherence." Ninety sounds, picked and in the game the same day.

**In the code.** A screen asks for what happens, by its name, through `GlobalClient/Utils/uiSounds` (the bank's
`UI/Shared`), never for another screen's cue by its path:

| Asked for | What it is |
| --- | --- |
| `Play("Stamp")`, `"Deal"`, `"CountLand"`, `"Back"`, ... | stamped; a card or a line comes in; a number lands; taken back or refused |
| `Reward(rarity)` | yours now, six sizes: a card taken, a purchase, a prize, where the wheel stops, LEVEL UP |
| `Unlock(order)`, `Play("Bought")` | a slot, a class, a receipt's line; a bought gun, which alone has the big one |
| `Reveal(rarity)`, `RarityStep(rarity)` | a rare thing shows up (Epic and up, the rarest of several); a climb's step |
| `Count(step, steps)`, `Tick(speed)` | a number going up or a hold filling; a run whose climb is its own |
| `Equip(material)`, `Unequip()` | a piece put on, by its data's `Material`, as it lands; taken off |
| `Land("GemLand", index)` | one of a stream. **Gems and XP that fly are heard from `UI/GemPayout`**: a caller plays nothing |

A screen with many beats adds them to a `NewScore()` beside the timings they belong to (`LobbyEnteringController`'s
pieces, `HudController/Results`): a beat 0.3 s late is dropped, never played in a heap.

**What a sound is.**

- **Name what happens, not the screen**: a new screen's moments go in `Review/Shared/places.py`, and only what nothing
  there says (a potion boiling, a reel) gets a round. A size is a rung of the one sound, never a sound of its own.
- **A screen opening is the exception, never shared**: each is laid on its own motion (the receipt's light gathers, the
  card falls, it lands). One for all, even in three sizes, "doesn't reflect any of that".
- **A sound lasts as long as its effects**: one blow under a bought gun's flash, turn and falling light was
  "underwhelming having in mind all the effects that appear".
- **A press that has a button has its sound already** ("why not just the click sound?"): only what follows the press gets
  one. A prompt held in the world plays the click as it goes through.
- **What is pressed again and again is a bag**: four or more recordings, another bag for the way back, shorter and quieter
  than a reward, what it is made of told apart. For the same reason a title worn or a relic poked plays a card or a
  rarity's step, never its reward (a Mythic's is 3.5 s long).
- **A sound that can repeat many times a second is shorter than its gap**: the cards' tick, 0.4 s long at up to twenty a
  second, was "too soundy" as a number's tick, though liked. Cut to 0.12 s and levelled at -19 it was picked.
- **What lands several times in a row climbs** ("They should go up in pitch if they land more than one per bundle"): a
  count a semitone a tick, half an octave at most over the run; things unlocked 7% each; a stream 3% each.
- **A climb in rarity is one short sound a step**, up a scale and a little louder, each step cutting the last (Ballarc's
  `rarityLook.Note`; `SoundsCore.PlayUICut`); only Epic and up land with a sound of their own. A voice a rarity on every
  step "stack on top of each other and its bad".
- **Two sizes of a ladder are two different things happening**, never one held longer ("Mythic is not really different
  from legendary"): measure it, `make_round6.py --ladders`. The old Legendary and Mythic cards were 0.9 apart, the ones
  picked 13 to 36.
- **What goes out never lands**: SQUAD WIPED's versions were sent back for "like a thump sound at the final". Picked: a
  switch, the power dying, a wind after it. `make_round7.py`'s `late` finds a thump.
- **The game's sounds are not music**: "you're going for some type of musical vibe with all the chords and little songs".
  Two chords picked for two rare moments (the wave's clear, the achievement's strike) are the exception. A win is a blow,
  its material thrown out of it and the machine's power behind it, and grows by weight, never by notes; done is a clamp, a
  latch, a slab landing. `Review/Shared/musical.py bank` scores it: three quarters of the bank is under 0.22, and a new cue
  stays under 0.3 but for gems and glass, which ring.

**Running such a round.**

- **The game's shipped cue is offered as it is, never as a layer of new ones**: rounds 2 and 3, mixed from shipped cues,
  came back as "I Don't like almost any". New versions are off packs' finished game sounds. A mix of two versions the user
  has just heard is another thing: they ask for it, and it ships as they heard it.
- **Offer a few whole voices** (steel, magic, energy, loot) and one with all of them at once, which is what the user took in
  198 of 240 earlier moments, and here for most of what was open.
- **Film the screens again first**: a film two weeks old showed screens that no longer existed (`Review/Shared/films/`).
- **Every page of the review keeps**: each version alone, find others, a comment, mixing two into one, and every whole
  screen playing from the start, its unpicked sounds marked as suggestions.
- **"Find others" twice in a row: ask what is off, then show every version offered so far on one page**, each under its round
  and letter. The invite was sent back twice; "let me see the ones of the invite of before" took one from the round that
  had been sent back (`make_round9.py`). Candidates from before a change of taste are made again, not shown.
- **A pick the user had in another of their games is offered as it is** when they name it, retro or not; they chose ours.

### This repo's bank and review pipeline

- **The bank** is `tools/sounds/Sounds.txt`, one Sound a line (`path|SoundId|Volume|PlaybackSpeed|bus|flags`, flags
  `Looped`, `PlayOnRemove`, `RollOff=<mode>`, `Min=`, `Max=`), built by `lune run tools/sounds/build.luau "$PWD"` into
  `sounds/Sounds.rbxmx` (Rojo's `ReplicatedStorage.Sounds`) and `src/Global/Shared/Utils/soundIds.luau`. A folder of
  Sounds is a bag of takes; `SoundsCore` rolls one per play. The file is not sorted: add lines without reordering it.
- **Every Sound in the tree comes with no SoundId**: a Sound in the DataModel fetches its audio on its own, so with ids
  every client downloaded all 2,397 at the join (performance/load-2026-12-13). `soundIds` holds each one's id by its
  path, and `SoundsCore` fills it in on the client as the Sound is warmed (`warmAssets`), looked up (`FindNamed`,
  `FindTakes`, `CreatePool`) or played. So a cue is only ever reached through `SoundsCore`: never read a Sound's
  `SoundId` or clone one out of `ReplicatedStorage.Sounds` by hand, and rebuild after any change to `Sounds.txt`.
  **A place's Studio can still hold ids from before** (Rojo never blanks a property its file leaves out): the AFK place and the Lobby kept 2,367 each until 2026-12-25, 200 of them of old takes. In Edit, count the Sounds there whose
  `SoundId` is not empty: it must be 0.
- **A take that is another played faster or slower is that take's id at its own PlaybackSpeed**, not an upload of its
  own: most bags are one take and copies a few percent off it, and each upload is one more download. `python3 -I
  tools/sounds/speed_copies.py "$PWD"` lists the bags whose every take matches the first resampled (correlation 0.97 or
  better) and identical audio under two ids; `--write` points them at the first in `Sounds.txt` (2026-12-13: 200 lines,
  2,345 -> 2,145 ids, 218 s of audio). Run it after adding a bag, then rebuild; code that sets a cue's PlaybackSpeed
  multiplies the take's own (`source.PlaybackSpeed * x`), never replaces it.
- **A level is a line, not an upload**: change Volume in `Sounds.txt`, then rebuild. Say so when handing over, so
  "louder" and "quieter" are asked for freely.
- **Uploads**: `python3 tools/sounds/upload.py <files>` as the user, shared with the group and both games by itself (`tools/asset_owner.py`; ids in `Assets/sounds/asset_ids.json`, keyed
  by file stem, so a stem must be unique). Every upload is silent until moderation approves it: check from a
  playtest's Client by starting each Sound muted and reading `IsLoaded` (PreloadAsync answers `Failure` for any audio
  the client has not played yet, approved or not: below). **An audio asset
  takes no new version** (Open Cloud: "Updating Audio is not supported yet"): a replaced file ships under a new stem.
  **The group's audio uploads are capped**: on 2026-12-12 Open Cloud answered 429 "The limit of 2000 has been reached.
  Please try again at 2026-12-25" with four event rounds shipping. The quota is the key owner's ("User does not have
  available quota"): the user's account, opened again on 2026-12-25, and since 2026-12-28 the only one (the second key is an alt's, which cannot upload as the user). Upload only picks, and a bag no bigger than it needs. **Spent again on 2026-12-31, until 2027-01-24 05:54 UTC.**
  Other accounts' keys (`upload.py --group`, on the user's word; each owns its sounds if its key has `asset-permissions:write`, else the group does): `.env`'s `ROBLOX_AUDIO_KEY_2`, `_3` and on, taken in
  order, the next as one is spent. `upload.py --room` says what each has left. The second is spent until 2027-01-11 05:37 UTC; the third (MolyiEZ3, owns its own) opened 2027-01-01 with 2,000.
  **"Asset has not been reviewed"** is a fresh upload, not a fault: approval took up to a few minutes (2026-12-17, 70
  files). `GET /assets/v1/assets/<id>`'s `moderationResult` says when; then check `IsLoaded` once more. A ship script that
  lists only what has no id yet (`Review/Shared/ship_picks.py new`) is simply run again after a dropped connection.
- **A sound is fetched as it is given its id, and the first play waits for it**: a cue the client has not played yet starts
  0.4 s late in Studio (about a second live), and PreloadAsync does not fetch audio (`Failure` on 13 of 13 takes, one
  at a time too, 2026-12-11). `GlobalClient/Utils/warmAssets` gives each Sound its id on its turn, a few in
  flight, and the id again to one the client has let go of (never a start and a stop: stopped while it loads, it holds the
  engine's sound step until it is in, frames of 400 to 800 ms on a phone, 2026-12-26): the Game place's folders as the loading screen's assets are in, a class's, a gun's, a worn trick's, an
  event's and the next boss's bank as they become someone's or come into play, and again each wave's countdown
  (`warmAssets.Refresh`), since the client lets go of what it fetched a minute or more ago. **The place's own lists
  and a `Set`'s are left out of that** (2026-12-20): with them a run holds 1,163 Sounds, more than a phone keeps loaded,
  and it was still loading 20-40 s into every wave (performance/phone, round 16). A `Set` asked for again (the stall, each
  rest) fetches what it has lost, and what comes next is fetched ahead of both. A new cue in a new folder
  joins its `PLACES` list or a family; a new event's cues are its prefixes in `EVENTS`.
  **A Sound given its id fetches its audio by itself, but is not kept** (2026-12-19, a Lobby playtest): given its id and
  never played, it was loaded 0.46 s later; played the moment it got its id, it started 0.45 s late; woken by the
  loading screen (all of `UI` and `Music`), it still started in 0.02 s three minutes on in the quiet lobby. A match lets
  go of its earliest fetches as it needs the room (`warmAssets`' `hearOnce`), so every cue a place plays is held by
  its list there, UI included, and a show that draws its own models holds only its sounds (`warmAssets.ShowSounds`).
- **Every cue has a rank**: Focus or Crowd, a loop on Beds, what is heard clear through slow motion on Clear (`SoundsCore`'s
  `CLEAR_PATHS`: the Cannon, the prompts; the user's, 2026-12-22: "some sounds should not be muffled on the time stop"), what GOOBER and Bravo say on Voice, beside Effects, so no muffle at all reaches it (a screen's, being down's; the SOUND EFFECTS slider turns both), a Sound made in code given its bus, an ally's copy under
  the player's own ("What is heard first"). Level it against the gun bed (`mix.py beds`) and the music.
- **Guns**: a gun with no `Sound` in its data fires silently until its round. The user wants no starter's sound
  standing in for another gun, and the old place's library sets are gone from the bank. A gun's round is judged on a
  film of it working (`tools/ree/viewmodel.sh`, `bodypose.sh` move each gun's slide, bolt, pump or break on every shot;
  a pump or break lands its far end 0.32 s after the shot, `gunAction.MOTIONS`, the cycle sound's delay).
- **Reviews** live in `Assets/sounds/Review/<Name>/`: `make_roundN.py`, `roundN/`, a README with the user's words,
  candidates, sources and picks, and a `ship_picks.py` that copies the picks to `Assets/sounds/<Group>/`, writes
  `shipped.json` and the bank lines. Levels come from `Review/Pistol/levels.py` (the body metric of section 3).
- **Levels**: previews use **one shared gain of -8 dB**; in-game targets sit **2 dB under the section 3 table**
  (`Review/Enemies/ship_picks.py` `MIX_SHIFT_DB`): pistol shot -17, enemy hit -18, kill -13, overkill -10.5, nuke -5.
  A gun is capped further by its held trigger ("The fight's mix"). `Volume = 10 ^ ((target - body) / 20)`, the body
  measured on the file as shipped. A pack's authored parts (start, loop, end) keep their balance: one gain, set by the
  loop.
- **Before a round is offered and before an upload**: `python3 tools/sounds/late_swell.py <folder>` lists every take
  that comes back after dying away ("The Lich class").
- **A later round loads the earlier one's helpers by path** and carries its letters on (round 2's first fire is E), so
  a letter names one candidate across rounds; a shared helper's change leaves earlier rounds' files byte-identical.
- **Every scene plays every pick made so far**, a challenger beside its pick, so a later round is judged in the fight as
  it will ship.
- **Name a file by what it is, not its candidate**: five moments of one voice family written as `<Family>.wav`
  overwrote each other.
- **A cue that builds into its beat ships with its lead**: the ship script bakes each pick again from its round's
  definition and returns how long it plays before its beat; the caller starts it that much early
  (`trexSounds.Lead`). A bag shares one lead: its takes are padded at the start to the longest.
- **Packs the user buys mid-review land in `~/Downloads/sounds`**: look there at the start of every round, copy them
  into the library (archive beside the unpacked folder), compare by checksum against what is already there, and say
  which candidates use them. A folder named like a scene release (`-DISCOVER`, an `.nfo`) is flagged for its licence.
- **A new thing's sounds prefer a source no cue ships**, a sweetener, sub or sparkle layer
  included: the user knows the bank by ear ("you're reusing some sounds we are already using", the Spatula). Already
  everywhere, so never a new thing's layer: Gamemaster's `collect_item_sparkle_pop`, ESM's `Designed_Bass_Hits`, Forge &
  Fantasy's `Impact_Powerful` and `Impact_Juicy`, FilmCow's `body fall`, Gamemaster's `punch_head_weapon_bat_impact`
  (the enemy hit), Plasma Core, ESM Fantasy, Gamemaster's `Magic_Spells`, the Lego pack. A layer the user picks anyway
  ships as picked; say so. Two exceptions, both the user's: a reference ("like X") opens X's family ("The Lich class"),
  and when a moment is sent back, the game's own shipped sounds may be offered in the row (the Mandrake class).
- **No library-wide source check before a round** (the user, 2026-12-12, after an hour of one: "Just use the sounds from
  the assets folder of the hdd disk. If you need to use the same ones as other things so it sounds good then go on"). Grep
  the other reviews' scripts for a chosen file, by its bare stem and, for zapsplat's, its number (files are named through
  patterns and helpers: `Club_Swing_{:02d}`, `zap(folder, stem)`), and say in the README which layers are shared.
- **Rounds built at the same time reach for the same unused families**: `ListAgents` and tell the busy sessions which
  families a round claims.
- **Recorded foley as a base is out of style** (see "The Lightning Staff", "The Lich class"): a weapon, class or
  creature starts from designed game sounds and the shipped cues of its kind; a recording is a layer under them, and
  the thing's own recordings (a whip, a dice cup, a reel) are its material.
- **A shipped move heard on its video plays the bank, not a review.** `Sounds.txt` holds the levels after the fight's
  mix. `Assets/effects/trex/mix_sounds.py` lays every sound a ror preview logged as `SoundsCore` plays it: a 3D one by
  its RollOff from the camera with an equal-power pan, a pooled one (guns, hits, kills, coins) unpanned and fading
  linearly to nothing at 150 studs (`POOLED_MAX_DIST`), a repeat within 35 ms dropped (`MERGE_SECONDS`). `--extra`
  lays a review's takes over a recording without filming again (and keyed by a bank path, swaps a shipped cue; a silent
  file takes one out); `--gain` fixes the gain. Decode a take in its own channel count: ffmpeg's mono-to-stereo upmix
  halves the power. How a preview logs sounds is VFX.md 25, "A clip to show".
- **A review's bed plays the bank, so a shipped cue can play twice**: once a round's own cues are in the bank, the bed
  leaves the round's group out (`bed_events`).

### A video's level is the game's level (2026-11-28)

The T-Rex's execution sounds were picked on videos and then, in the game: "I didn't even hear the cloth movements."
The wiring was right; the videos were not the game. Before a round's videos go out, and again before handing over:

1. **One gain for every video of the round.** `mix_sounds.py` brings each mix's peak to -1 dB unless told otherwise, so
   a quiet scene came up 7.7 dB and a loud one went down 8.3. Pass `--gain <dB>`, the same for every video compared
   (the loudest one's), and say it in the report.
2. **The video plays what the game keeps playing under the scene**: the crowd's idle groans (10-18 dB over the scene's
   quiet cues) were in no video. A scene with a voice of its own holds them (`EnemiesController.Hush`); for anything
   else that plays on (music, a held trigger), log it in the preview or lay a bed.
3. **Nothing ships under the floor of what it plays beside.** By `PlaybackLoudness` times Volume, a T-Rex step is about
   400 and its quietest accepted fight cues 90-110; cues at 35-75 were not heard. Level a small cue against the quietest
   cue already accepted in that fight.
4. **Measure the game, then hand it over.** `tools/sounds/studio-levels-probe.client.luau` (its header says how to run
   and remove it) prints each cue as the client plays it: Volume, loudness, distance over Min, bus Volume and muffle. A
   cue missing from its lines did not play. In a playtest wait about 55 s before bringing a boss, stop the rounds and
   clear the crowd first (Animations.md section 19).
5. The settings' SOUND EFFECTS slider (0.5 by default in the test) turns every world cue alike: it is not why one cue
   is missing.

### Where a one-shot is heard from (2026-11-22)

The listener is the camera, so a 3D cue at a position copied once (`root.Position`, the camera's) stays there while
the body walks off and the camera turns, and slides into one ear ("going to a left - right ear"). Pick by who the
sound belongs to:

- **A body's cue rides the body**: `SoundsCore.PlayNamedOnPart(group, name, part)` on the root (an arm for a throw),
  for one's own body and a teammate's. With the default Min (10) the taker hears it 2 dB under the preview from 12.5
  studs behind; a Min past that keeps the preview's level.
- **A squad-wide moment is flat**: `SoundsCore.PlayFlatNamed`, no position, still on its bus (the nuke, a heal for
  everybody). Never "at the camera".
- **A cue at a place stays there**: `PlayWorldNamed` for what does not move or rings shorter than anything moves (an
  enemy's cries and blows, impacts, a telegraph's blow, a placed thing).

Pooled cues (`PlayPooled`: guns, coins, kill hits) play flat from SoundService and only fade with distance.

### Pitch runs (2026-12-12)

A cue whose pitch steps with progress (a gauge filling, a countdown, cards dealt one by one) plays through
`SoundsCore.PlayWorldClimb` or `PlayUIClimb`, never `PlayWorldNamed` / `PlayUINamed` with its speed set after: those roll
a take each play, and a bag's takes differ in pitch by as much as a step or more (`PodCharge`'s by 44%, the UI tick's two
by 8%, and two takes always alternate), so the climb is heard as noise ("the pod's tick doesn't pitch up like the
Crusher's"). The Climb plays always pick the bag's first take by name; the cue's other plays still roll.

### Nothing sounds on load (2026-11-28)

Pressing Play on the lobby once played four cues under the loading screen. Each was a cue tied to a change that read
the player's first state as a change:

- **A sound on a derived value must not fire on the value's first read.** A screen built at startup runs its effects
  once; a stamp starting at `-math.huge` reads as long finished. Start the watcher from the value's resting state or
  skip the first read (`Parts.OnChange`), and keep one copy of such a watcher (`GlobalClient.UI.GemFlight`): the bug
  lived on in a hand copy after the shared one was fixed.
- **A cosmetic replicated per player sets its first word straight on.** A character is in before its profile, so what
  it wears arrives after it. The client sets the first word it hears for a player silently (`BackGunController`,
  `EquipmentWearController`), and the server sends that word on data load even when it is "nothing".

Check with a probe, not by ear: a `ReplicatedFirst` LocalScript wrapping every `SoundsCore.Play*` on the module table,
printing each call with `debug.traceback()` for the first 25 s. A clean load prints nothing but the mouse's hovers.

### The Human kit (`Review/Abilities/`, shipped)

- **Level a 3D cue for the distance it is heard from.** Guns, hits and kills play pooled and flat, so a decoy with Min
  8 heard 40 studs out played 16 dB under its preview, and even the caster's own cues 4 dB. Min covers each ability's
  own reach (50 for the decoy and foam, 150 for the beam).
- **Echo and poor recording sink a candidate whatever its material** ("they have some echo in it, they weren't
  recorded that good"): measure ring-out and noise floor before offering. Dry close-mic foley replaced them.
- **Takes vary a little, always** (the user, 2026-12-30: "when you hear them again and again you start to see patterns and its bothersome"): a bag is never copies of one
  recording. On `Assets/sounds/Review/MeleeSpecials/together.py`'s measure short takes stand 2.0 to 3.5 from each other (0.8 to 2.1 was "exactly the same", 3.0 to 6.3
  "really different from one another"), a long start or stop 3.4 to 5.0; 8 takes for what is heard over 3 times a second, 6 at 1 to 3, 4 below. The variety is in the
  recordings, never a pitch set from code.
- **A paid weapon is measured as it plays, beside the loved ones, over what is round it** (the user, 2026-12-31, in the game: the Vacuum's run, all of the Jackhammer and the Katana's finish "super underwhelming having in mind their
  rarities", each of them picked "D" on a page a day before). Heard alone all were good; as played the Vacuum ran 7 to 9 dB under the Laser Cannon's beam and hardly moved, a pound had 25 dB of nothing under it (the Minigun 9), the Break's slabs
  were never heard to land, and the Katana's reward stood 3 dB over the cuts before it and began 0.045 s after its flash. `Review/MeleeSpecials/round6/why.py` measures that. **A machine that works harder has a second loop that comes in with the
  work** (`Load`, the Vacuum's bag), not only its volume and pace. **A louder loop covers the cues over it**: they are raised with it (Gulp, Full, Blast). The page shows what is in the game now as a row of its own (N). All eight new ones: D.
- **A take that stands out in pitch spoils its bag** ("too acute"): compare each take's dominant frequency.
- **A foley file often holds several events**: split a file into its events (gaps 40 dB down) before layering it.
- **"A little bit" gets two amounts** (light, 9 dB under the head, and more, 5 dB under): it saved a round.
- **A pop has to be a bang**: "it should be bigger and stronger".
- **A weapon's end is low**: a power-down at 1-4 kHz "sounds like a toy, not like a real serious weapon".
- **A beam that burns for seconds needs an authored laser loop** ("none of these sound like a real laser / ray loop"):
  the user bought AbsintheMedia's Death Ray (start, loop, end). Check a loop with `sfx-inspect --loop`.
- **A charge that builds into a beat is cut under it** (80 ms after the landing, a 100 ms fade).
- **A volley is heard once**: N bodies letting go on one frame play once (the 35 ms merge still lets a nearer one
  through).

### The Gold pack (`Review/GoldPack/`, shipped)

- **A cue over a stream it does not own carries only the ends**: a hit on the buy and a closing hit on the last coin
  landing, previewed with the real coin takes on the shower's own schedule.
- **A named "coins payout" file is not a payout to the ear**: 98% over 6.5 kHz.

### The upgrade's level-up on the body (`Review/UpgradeBody/`, C shipped)

- A coda after a cue that already celebrated is previewed after it and sits under a personal reward.
- The pick counts the rings: one rising zap a ring (three takes so no two match) and a low hit on the halo.
- A cue wired before it has a take is skipped by `PlayWorldNamed` until the bank has its node: shipping is a bank line.

### Bullet impacts on the arena (`Review/SurfaceImpacts/`, G and N shipped)

- **Count the maps' materials before building per-material cues**: both maps are Plastic bricks, so one bag
  (`Impacts.Brick`) plays on every surface; panes have their own.
- Glass bullet hits in the library are hiss (25-63% over 6.5 kHz); a glass knock read as "ice breaking": the pick is
  an ice shard hit over a bullet into ice.
- **A miss is heard where it lands**: Inverse from Min 60, a normal shot's reach.

### Casings on the floor (`Review/Casings/`, E shipped)

- **A contact cut out of a rattle needs its whole ring**: takes ending 26-51 dB under their peak were "cutted out at
  the final". Keep only contacts that ring out 40 dB before the next starts, each to 45 dB down.
- **One cue a bounce, as it is drawn**: a landing take on the first bounce, a bag 6 dB lighter on the second.

### Debris bricks on the floor (`Review/Debris/`, J shipped)

- **A real toy brick is mostly click** (44-77% over 6.5 kHz): the pick is Stormwave's Lego drops through a 6.5 kHz
  low-pass, over plastic, wood and designed stand-ins.
- **A drop is a chain, so keep it whole**: contacts 10-150 ms apart overlap, and cut-out contacts were "cutted too
  early". Plot a take against its source before offering it.
- **A take with its own rattle plays once**: the brick's second bounce is silent.

### The Skeleton T-Rex (`Review/TRex/`, 37 cues shipped)

Twenty rounds; the README has every pick and the shipped table (cue, caller, lead).

- **A boss sounds real and deep, not arcade** ("too arcadeish"; steps "should be deeper, something big is stepping").
  Deeper meant less above the body (a rock crash's crack made the stomp "too acute"), not more sub.
- **Deeper is slower, not duller.** Spines slowed and low-passed at 1.5-2.5 kHz were "underwater clips": 0-0.5% of
  their first 300 ms at 3-6.5 kHz, where approved body cues keep 1.2-3.2%. Slow the cue, keep its air under the 6.5 kHz
  ceiling, turn a bright layer down rather than filtering it (`make_round17.air`). Muffled suits only what is muffled in
  the world (a crack under the floor).
- **A cue is as long as the motion it voices**: a whoosh holding two swings read as two tail swings. Read the clip
  (`Assets/models/Bosses/TRex/anim/trex_clips.py`) and envelope every layer of every take for a second event.
- **The voice is one creature, picked as a family**, the full roar first: roar, short roar, idle, bite and death cry
  from one animal's recordings (Fusehive records each creature in every mood). A voice needs its build: takes peaking
  in 50-120 ms "start too fast like a snap"; pick by attack time and lead the cue so the voice ARRIVES on its beat. The
  build never reaches back over a different motion (a roar led 0.36 s was heard while the head still reared: the rear
  takes its own breath in).
- **A death comes apart and lands**: the cry, a collapse, the fall.
- **A boss's warnings land silent**: its own moves voice its blows.
- **A new moment of a move starts on the cue it grew out of**; a cue of its own waits for a round on its video.

### The T-Rex's Rebuild (`Review/TRexRebuild/`, every moment picked in three rounds, shipped 2026-12-18)

Ten moments on a clip the game does not play yet, judged on its film in the pit with the Intro's own roar, step and bite
after it; the README has the user's words and every pick.

- **Bones are recordings of bones.** Wood blocks played slow (the T-Rex's own "closest thing to dry bone"), a heavy wood
  clunk, rock knocks, wood and stone together, a clunk sped up: every one sent back ("too heavy", "like tiny bones",
  "doesn't go with bones", "too weak or thin"), the jaw's and the crack's with them. Picked at once: Smartsound's colossus
  stepping on bones (`Step_On_Bones_02`, its four steps cut into takes) for every clack, the jaw and the crack.
  The library holds little else (the Soulslike pack's two skeleton deaths, the Bone Breaks pack's two dry snaps): a
  new bone moment starts there, and past it a pack is bought or generated (ask first).
- **Between two that are "too much" and "too little", offer the middle three ways** (his stomp made smaller, b with a
  deeper thud and a quake under it, his own step with the bones after it): the middle by weight was picked (e).
- **A page whose moments name others heard WITH them must name only moments still on the page**: round 2's listed
  round 1's picks (they play under the film now) and nothing played ("I Press play and doesn't play anything").
  `review1.py` keeps only those on the page; run `test_page7.mjs` on every round's page before it goes out.
- **ffmpeg deadlocked muxing AAC at `-b:a 192k`** from a 24-bit mono WAV onto a copied video (threads waiting on each
  other, deaf to SIGTERM). Leave the bitrate out.
- **One gain for the round's films**: -8 put the crack 1.9 dB over full scale; all three rounds at -11.
- **Shipped as heard** (`ship_picks.py`): each pick built again from its round, every take (a bag at one gain), the
  Volume bringing each back to the body level the page played it at; each the same to the sample as the review's take
  (correlation 1.00000), so nothing heard changed on the way in. A take the films laid on its moment has no lead.
- **A moment of the clip may voice the same thing elsewhere**: the heap shivering between bosses as the way fills plays
  the picked stir, quieter (0.55), once every 4 s at most and only past 60% of the way: the same event, not a new cue.

### A boss or giant creature: the order that saves rounds

What the user took, in the order to offer it next time:

1. **Judge on the boss from round 1** ("I need to check them exactly how they go with the trex"): the preview prints
   `CUE <name>` where the game plays a sound (`Assets/effects/trex/preview_trex.luau`), ree keeps it in
   `record/events.json`, and `Review/TRex/make_videos.py` lays each take there (lead early) and muxes it on.
2. **Time against the game's clock, not the clip's**: the intro slows for the roar (`BossesCore.IntroClock`), and a
   roar sized to the clip "doesn't last the whole intro animation".
3. **Scale is one decision for the whole creature**: the roar at 0.8 speed, then every voice and body cue at it
   together (steps 0.8, stomp 0.9). Check by the hit's centre (FFT over the first 200 ms): a bigger event lands lower
   (a stomp higher than the steps read smaller than a step).
4. **Size is the tail, not level or brightness**: the step slowed, with pebbles shaken loose 0.12 s after, 16 dB under
   (Gamemaster `rock_smashable_falling_debris`), and a dark reverb. Rejected: harmonics for small speakers, short steps
   with a foot's contact.
5. **A wet layer swells in under the hit**: reverb reaching the hit's level 0.1 s after was heard "two times". Ramp the
   impulse in over 150 ms, 10 dB under (`make_round10.swelling_reverb`).
6. **Level a cue with an added tail by its dry hit**, so the tail comes on top.
7. **Clear the music for the set piece**: `MusicController.Duck` takes Tension to 20% over the intro.
8. **Reach the whole fight**: a boss's cues take Min = its longest reach plus the camera's distance (the T-Rex: 100);
   at Min 45 they lost 3-7 dB where it is fought.
9. **Find the silent stretches by measuring the clip, not watching it**: a bone's turning speed against its parent,
   every frame, names each move (`make_round12.neck_curve`). Do it for **every** clip before calling a boss's sound
   done ("if there is another time of dead silent that the trex is also moving ... make it have a sound"):
   `Review/TRex/make_round19.py silences` lists stretches where a bone turns over 40 deg/s while the cues sit under
   -45 dB. The ror preview runs about 0.055 s behind the clip's markers.
10. **A big voice lasts until the next one**: "falls short". Taken: the roar to 0.4 s after its beat, then stretched
    1.34x by `rubberband -3 -F` (formants kept), a hall under it 10 dB down, the stomp's rumble 14 dB down. A sustained
    voice takes its wet 10 dB under.
11. **Small moves are quiet, and voiced by the creature's own material.** Whooshes, a rope creak, wood-block clacks and
    a bright grind were "too cartoonish ... too loud for a little movement". Taken, 13 dB under a step's peak: the
    boss's own slowed snort, its growl low and short, its body grinding slowed under 1.8 kHz. For a small move offer the
    bank's own breaths and growls and a low body texture first; no whoosh, rope or wood.
12. **Shape a texture by the move's speed** (`make_round12.shaped`), and level short layers by their 10 ms peak (a
    0.3 s whoosh by body came in 10 dB over the steps).
13. **Ship one cue without touching the rest**: `ship_picks.py copy <Cue ...>`, a new file name, then its line by hand
    and `build.luau`. Never `ship_picks.py lines` now: it undoes the fight mix's rolloffs and gains.
14. **A cue shipped after the mix pass takes the mix's offset of what it was judged against** (`Review/Mix/README.md`:
    steps +3 dB, one-offs +1 to +2, the roar 0).
15. **Before a cue is offered, check the game can start it there**: a cue voicing one outcome of a server decision
    starts no sooner than the client hears of it (panting from 0.55 s played through turns decided at 0.6). Read the
    server's phase code for each new cue.
16. **Never end-fade a cue that ends on its loudest** (a breath in leading into a roar): trim where the track falls
    55 dB under its peak (`ship_picks.trimmed`).
17. **The preview plays every cue the game plays, where and when**: add a scene for a move no scene shows, put each
    `cue()` at BossController's time and conditions, and check `events.json` lists every cue.
18. **A round's script builds from the file the round started from, never the shipped bank** (it broke when its own
    pick replaced the bank's file).
19. **A cue of layers each levelled by its peak ships at its own track's level**: Volume only undoes the bake's gain,
    then the mix offset.

### A horde creature's voice (`Review/Mummies/`)

The order is "How a new sound is made here"; this is what only a crowd's body adds.

- **A type's voice is one creature in every cry it has**: the one picked for its first cue (its climb), in other moods
  for its groan, wind-up and death. Offer voices apart from the rest of a cue.
- **A voice goes on the frame its head or arms give one** (a roar with the mouth open, a breath as it stands up). A
  groan is the calm one: it plays every two or three seconds, where a roar or a screech would tire.
- **A wind-up's cry is gone by its blow** (`Delay`), and tells the blow: what moves in it is heard under the cry.
- **Many die at once**: a death is 1 to 1.5 s and checked in a crowd under fire (`film6.py`'s second film).
- **Types differ by pitch centre** (`alike.py`: from 100 Hz for the Colossus to 800 for the cat), and two types on one
  creature by speed (the Priest is the Mummy's at 0.88).

### A boss's scene with a player in it (`Review/TRexExecution/`, 27 files shipped)

- **Name every sound on the video** ("I don't know for what this sound is"): each video shows the cue's name and letter
  as it starts (`make_round2.captions`), and the report is a table of name, what it voices, when.
- **Everything heard is a candidate**: reused cues added to fill silences drew "you added sounds without letting me
  choose them ... don't additions without revision". Offer each with versions, the game's own sound as one of them.
- **A sent-back sound returns in about four versions**, lettered on; video n plays each cue's n-th new version with
  every pick so far.
- **Leave sources at their own speed and brightness**: everything slowed and under 5-6.5 kHz was "recorded with a bad
  microphone", "cheap". Slow only what must be deeper.
- **A cue never stops dead**, even under the blast that covers it ("cut out in a snap"): 0.1-0.4 s out.
- **A looping moment gets several takes as long as its loop** ("will obviously be noticed"), and they sound alike.
- **Count the motion off the clip**: five hits under seven head swings ("you need one or two more hits"). Read the
  bone's turn-arounds; the scene's beats and the sound then mark the same swings.
- **The player in the scene needs sounds as well**: clothes in the air and on each reach, feet landing, the grab. A
  candidate's moment can be added to a copy of `events.json` and laid with `mix_sounds.py --extra`.
- **A reused recording judged at a boss's distance gets a line of its own** with the boss's rolloff (same asset id);
  the original line stays.
- **One sound that replaces another system's takes a switch there**, not a second sound on top (`reviveFx.Spill`'s
  `isQuiet`). A wait's loops fade as the scene starts (`trexSounds.FadeOut`).
- **Ship from one folder**: each later round rebuilds every pick so far beside its new versions.
- **Other libraries**: the user's other games hold designed material the library lacks (Guns N Goblins' grenades,
  Megabonk's dragon breath and statue burst: `audio/AllSamples` in each). The blast came from there.

### The body awake before an execution (`Review/Crawl/`, all seven cues shipped)

`Sounds.Executions` (`Fall`, `Flung`, `Land`, `Slap`, `Drag`, `Netted`, `Yanked`), said by `BossController/Execution`'s
`bodySound`. Not heard in the game yet.

- **An avatar's body is cloth and a padded bag, not a shoe, stone or plastic.** Every pick was soft: a holdall dropped,
  a ball caught in a glove, a sports bag's cloth dragged, a whoosh over a shirt, rope and a rucksack. Lost: stone steps
  and skids, shoe scrapes, board slides, toy bricks, low body thumps. The one hard sound kept is the stone landing for
  a body thrown onto the floor. Start the next body's round from bags, gloves and cloth.
- **The game's own sound as version A is still worth offering**, though no longer the likely pick.
- **A cue sent back with no reason comes back from other kinds of thing, each kind once**, not five takes on the
  nearest miss: the pick was the kind furthest from the five that failed.
- **A cue that "ends with a stop" was cut on its loudest moment**: measure where a source peaks before choosing its cut.
- **Two sounds combined are checked for one event or two**, and the other reading offered beside it.
- **A preview logs a body's cue under the group the game plays it from**, never a boss's (names clash).
- **A round's first build is checked against the code it voices** (a cue the game no longer played, a camera that lost
  the body) before anybody listens. A helper session can build a round from a written brief; check its captions,
  tracks, peaks and cue times before it goes out.
- **Level a short take by its loudest 10 ms, not its highest sample** (by the sample, a landing came out 10 dB low).

### The Spider Queen and her young (`Review/SpiderQueen/`, 69 cues in the bank)

66 cues under `Bosses/SpiderQueen/` (Collapse and Fall stay the T-Rex's by the user's choice; ShieldUp and ShieldBreak
are every shielded boss's, her sacs included), three under `Enemies/Spiderling/`.

- **A folder for every sound on the videos, and a note in each** ("explain which sound is for which thing"): every cue
  its videos play, each with `0_What_this_is.txt`, and a `TABLES.md` by what she does. A picked cue's folder goes
  ("Remove the folders of the ones I already choosed"): picks live in `picked/`.
- **Picks come as merges** ("L Merged with N", "Combine G and H"): two versions played together, two voice families at
  once, or several versions rolled as one bag. Build them as asked and mark them ASKED. A cue offered in one version
  only ships as it is.
- **On every cue of a fight, tails stack into a room.** The T-Rex's step space on every foot and a hall under every
  voice was "like the player being in a cave"; the space went to 1.0 s at 24 dB under, and the steps, played every
  other landing, shipped with none.
- **A boss's weapon is designed, not recorded**: knife sharpeners and scabbards were "too realistic"; designed draws
  over a magic charge, a designed block with a metallic sting, a designed strike with a magic ring-out were picked.
- **A sound shaped to a motion settles after it**: grinds cut at a turn's end "finish in a snap". Each falls at most
  45 dB over 0.45 s after the move (`make_round9.settled`). A take's level 100 ms before its end: the taken ones sit 27
  dB or more under their peak, snaps 5-17.
- **Find a creature's head turns the T-Rex's way** ("needs sounds when it looks left and right just like the trex").
- **A death with a burst needs its own cue when the burst cue repeats** (her quarter-health Shatter): `Burst` on the
  killing blow only.
- **An enemy with no preview is filmed from its own clips** in Blender (`film_spiderlings.py`). Her young take the
  crowd's levels and reach; `enemyImpacts.DEATH_SOUND_VOLUME_SCALE` applies to them too.
- **Only lay what changed** ("Don't create all the videos again"): render only the scenes a round's cues play in.
- **A cue shipped again takes new stems**, its old entries out of `shipped.json`, its lines swapped by hand. A pick that
  is the game's own sound is bank lines on the same asset ids.

### A boss's blows and its hurt cry (`Review/BossHits/`, hit C and cry 1 shipped)

`Enemies.BossHit` plays on every bullet that lands on a boss (`EnemyImpacts.EmitBossHit`, at most 15 a second);
`Bosses.TRex.Hurt` voices each quarter of its health.

- **A cue on every bullet is short and sits under the one-a-body hit**: 0.22 s takes, the last 0.1 s faded, -21 against
  an enemy hit's -18.
- **Judged on the fight**: one film of the boss under a minigun, a sniper and a shotgun, the sets laid with `--extra`.
- **A skeleton boss took the dry heavy knock of its own material** (single rock hits on dirt, slowed), as its steps took
  stone. A bag ships at one Volume as the videos played it.
- **A hurt cry comes from the creature's own family**, picked by how long it holds against the rear.

### The fight's mix (`Review/Mix/`)

"The boss sounds cannot really be heard with all the bullets going on." Each cue had been levelled alone.
`Review/Mix/mix.py` measures the bank as heard (`levels`), a held trigger of every gun with its hits and kills
(`beds`), the boss's cues at the distances it is fought from (`boss`), and renders before / after (`render`; `--before`
reads `before.json`, the old lines saved first). Its README has every number.

- **Level a gun by its held trigger, not its shot**: a stream is louder than one shot. No held trigger goes over
  -17.5; a slow gun keeps its heavy shot (Sniper -12) because its gaps keep the bed low. Run `mix.py beds` before
  shipping a new gun or fire rate.
- **Measure every line, including the ones no review shipped**, and look for two bank paths on one asset id.
- **Hits are part of the gun's bed** (a hit a shot adds 3-4 dB): `Enemies.Hit` is -18.
- **Judge a boss against the bed, never alone**: its attack voices above the loudest bed, its steps level with it.
- **The music is not the masker**: Tension at its peak is -30 or under.
- Library audio fetched from Roblox is kept in `Assets/sounds/Library/<asset id>.ogg`, which `mix.py` reads.

### The bank's outliers (2026-12-08, `mix.py levels`)

Each cue against its family: nothing too loud (the -5 to -7 cues are ultimates, roars, the biggest blows); too quiet:

- **A bag given another bag's Volume** (KillBig copied KillHuge's 0.45 with files 11 dB quieter). After copying a
  Volume, measure the bag.
- **A quiet recording at Volume 10 is Roblox's ceiling** (`Equip/Cloth`): louder needs the files normalized.
- **A melee swing is its shot** (the Double Axe's rule, below).
- **A fast gun's ring sits 9-13 dB under its shot.**
- **A take of near silence** (0.26 s of hiss as a gun's ring) is out: measure what a ring cut from a recording holds.
- **A ring may be shared by guns of one kind; a casing is never a ring** ("the shells are no ring").

### What is heard first (2026-12-11, `Review/Priority/`)

"Because of all the sounds of the game, like the coins, the hits onto the enemies, etc. I don't hear the things that
matter, like my weapon sounds, the sounds of the events like the chest popping off." Levels alone could not fix it:
every cue was on Effects at one rank. Games rank sounds and let the important ones win (Frostbite's HDR audio,
Overwatch's importance system), duck the rest under them, and cap how often a stream repeats. This game does the same.

**For every new sound:**

1. **It is Focus or Crowd by what it is, not by how loud.** A moment is Focus: the player's shot, an ability, an
   enemy's blow, an event, a boss. A stream is Crowd: anything played many times a second or by the crowd (coins, Gems,
   hits, kills, crits, cries, casings, debris, steps, an ability's `*Hit`, an ally's shots). `SoundsCore`'s `busFor`
   routes the bank by folder: a new top folder of streams goes in `CROWD_FOLDERS`; anything else is Focus.
2. **A loop is a bed on Effects itself**, neither ducking nor ducked (a `Looped` line is routed there): the totem's hum
   (-14) on Focus would have held Crowd down for the whole event. A Crowd folder's loops (the horde's feet) are Crowd's,
   and so is a loop named in `CROWD_EVENTS`: **what stands all over a map hums at -30 or under and only up close**
   (`Events/MapCrystalHum`: the event's `CrystalHum`, -22 and full to 60 studs, hummed over most of the cave: "its
   bothering me"). So is a monster's loop (`BurstTick/Buried`, `RockWorm/Trail`). **A loop that several of a kind play
   is voiced on the nearest one or two, never on each**: five buried ticks at -15.5 were -8.5, over any gun
   (`tickFx`'s `pickVoiced`, the event crystals' `pickHums`).
3. **A Sound made outside the bank takes its bus itself** (`heliRig`'s `sound`, `arenaMap`'s `busSounds`). One with
   no `SoundGroup` plays straight to the output, past the Effects bus (0.5), the slider and the duck: the aircraft's
   rotor did, at -3.9 near it, as loud as the nuke for a whole scene.
4. **An ally's copy of a cue plays under the player's own**: ally shots from pools made on Crowd
   (`CreateVariantPools(..., ESoundGroups.Crowd)`), ally hits, kills and crits at `OTHERS_BLOW_VOLUME` (half),
   a squadmate hurt from a bag of its own at half (`Squad/Hurt`: `UI/Hurt` is flat and plays on remove).
5. **A stream is rate-capped where it plays**, never once a frame: coins and Gems at most ten a second
   (`LAND_SOUND_GAP_SECONDS`); three layers a frame summed to -13.5, over a shot's -17.
6. **A bed or a track is levelled against what must read over it**: the rotor at -16 near it, under its scene's cues;
   music at `Tension`'s 400 ms median (-30.4), under the quietest cue played over it (the countdown tick, -24).

**The duck** is a `CompressorSoundEffect` on Crowd keyed by Focus (`SideChain`), made on the client (`DUCK`). It
follows the textbook law: Crowd goes down `(level - Threshold) * (1 - 1 / Ratio)` dB, the level reading about the
cue's in-game dB (section 3, Volume and distance in). At -24 / 2: a held trigger (-17.5) takes Crowd down 3 dB, an
event's cue (-12) 6, a chest opening or the nuke (-4) about 10, anything under -24 nothing. Retune `DUCK` or a cue's
bus before any Volume. Engine facts measured for it:

- The side chain hears a group after its Volume: a new SoundGroup is 0.5, which read 9 dB low (Focus and Crowd are 1).
- With the trigger group silent (never played, stopped or destroyed) it does nothing; with `SideChain` nil it
  compresses its own group.
- Attack takes 0.01 (the API page says 0.1 is the least).
- A group inside Effects goes through Effects' Volume and effects (the slider, the muffle and the dull reach it).

**Measuring the mix in Studio.** `Sound.PlaybackLoudness` is taken before the Sound's Volume and every effect, so it
cannot see a bus or a duck. Record the output instead: `parec -d <sink>.monitor` while a playtest's Client plays the
sounds (`execute_luau`). Studio is silent while its window is not focused, and the monitor takes every app's sound, so
ask the user to focus Studio and pause the rest; a capture of Studio's own stream (`pw-record --target`,
`parec --monitor-stream`) recorded silence. Two signals are told apart by giving them separate bands (a hiss kept over
7 kHz, a hum with nothing over 6 kHz), each setting against a disabled baseline. Mute the game's buses and build a
mirror of them for the probe, so the match's own sounds stay out; never require `SoundsCore` in a probe (its copy adds a
second Duck). To find Sounds on no bus: every Sound outside `ReplicatedStorage.Sounds` with no `SoundGroup` in each
place, and in a playtest every Sound added for a while (`game.DescendantAdded`, the group read a frame later).

**Fixed on 2026-12-11:**

- The fight (recorded: the player's rifle with hits and kills and their coins, an ally's SMG, the crowd, a chest at 3 s,
  a jackpot at 6 s): the bed -19.3 to -25.9, the chest 4.4 to 9.3 dB over it, the jackpot 2.5 to 5.1.
- The aircraft: loops on Effects, hydraulics on Focus, the rotor 1.3 to 0.32 ("the helicopter sound is too loud").
- PirateCove's six cicada loops (no bus): on Effects through `arenaMap`. Nothing else in either place is on no bus, and
  the client makes no character sounds of Roblox's own.
- The lobby (measured, not heard): its UI cues sit on their roles (click -13, hover -22; the shared ones since 2026-12-17:
  a number's tick -19, a Gem or XP landing -17, a card -16, a stamp -15, a piece put on -13, a reward -12 Common to -6
  Mythic; the countdown tick's -24 is the user's). The masker was the music: `Music/Lobby` at 0.45 ran 4 dB over `Tension` (400 ms
  median -26.3, loud passages to -19.8), over the countdown tick. Now 0.2: 0.28 was matched to
  `Tension` at its full level, which a fight never reaches (0.15 to 0.95 of it), and the track itself builds, its last
  minute 10 dB over its start. A track with no local copy is fetched with `tools/oldplaces/fetch.py` into `Assets/sounds/Library/<id>.ogg`.

### The next gun can be paid for, the ultimate is ready (`Review/GunReady/`, E and C shipped, one round each)

Heard over a fight as its tag lands (-11 dB; the ultimate's -9). Round 1 as first built was all over 4 kHz (-1 dB): a rack,
coins and clicks have no body of their own, so a struck plate and a mace carry them. `uiSounds.Play("GunReady")`, `"UltReady"` (steel struck, magic climbing out of it).

### The surprise gift toast (`Review/InviteGift/`, D shipped)

- **A cue the user names is reused as is, everything else gets its own** ("get new sounds other than the 'coming in'
  sound").
- **A button is never given a sound of its own**: every `Components.Button` plays the universal hover and click
  (`Components.ButtonSounds`). "Don't come up with new click / hover sounds, use the universal ones". A UI piece's round
  covers only its own moments, never its presses.
- Gems on offer sit under Gems paid (-11 under -8.5).

### The Starter Pack's badge (`Review/StarterPack/`, 12 cues and the game's stamp shipped in two rounds)

- **A pick can replace a shared sound**: its sticker is `UI/Shared/Stamp` now, everywhere (the user's words). It stands at the
  old one's level, the badge playing it louder.
- **A burst of many landings reads by its dips**: burst -10, each landing -14 to -15 with the level falling between them, and
  the name -8 out of the deepest dip. What comes again and again (its call every 7 s) stays silent.
- **What spins on a fixed curve is one baked file** (the prize wheel's 32 pegs), a turn cutting the last one's
  (`PlayUICut`). Changing `Badge.luau`'s `spin`, `BURST_AT`, `ROLL` or its ending (`PULL_AT` to `SHUT`) asks for a new bake.
- **"What sounds are you using here?"** is answered on the page: a button for each layer of the cue.

### The bundles' badges (`Review/Bundles/`, 27 files shipped in one round)

What each bundle's things land with, what they do under the hand (one baked file on every thing's act, `Badge.luau`'s
`acted`) and the price popping in, under `UI/Bundles/<Bundle>` (`Looks.luau`'s `Sounds`); a landing starts with its
thing's flight, `Timing.FLY` before it lands. Changing
`Looks.luau`'s `Leaves` or an `Act`, or `Tune.ACT`, asks for a new bake.

### The Mini GOOBER (`Review/MiniGoober/`, round 1's suggestions shipped)

`Sounds.Equipment.Goober` (`Voice.<face>`, `Pop`, `Throw.<good>`, `Bomb`, `Kit`, `Bag`) and the badge's
`UI/StarterPack/Goober` and `Rifle` (the Revolver's landing is in `Revisions/StarterPackRevolver-v1`).

- **A worn piece's act is voiced on the trick's own clock**, never the drawing's (`EquipmentTricksController/Tricks/Service`
  reads `MiniGoober.Act`): his act still throws when nobody sees him make the thing, and is heard then.
- **A take baked with a lead is shipped trimmed to its beat** where the lead is silent or 27 dB under (`ship_picks.py`'s
  `TRIM`); a wind-up keeps its lead and is played at its own beat (the throw at `WIND`, 0.3 s before it leaves).
- **GOOBER at his small size is his stall's cues 1.18x as fast** (the cap, the draw), offered beside new families.
- **His face's sound plays on every throw and on a change to hurt**, never on the first word (a late joiner's).

### GOOBER's WELCOME BACK and the toy aura (`Review/WelcomeAura/`, 44 files shipped in one round)

`UI/Welcome` (`ComebackController`'s scores; baked on `Timing.luau`: a change there asks for a new bake), his three lines in
`Voices/Goober`, and `Equipment/Collector/<cue>/<toy>` (`toyParade`'s `Toy.Sound`).

- **A cosmetic worn all day is heard only when something happens to it**: the toys' hops round a wearer and their cheer
  every 8 s stay silent; climbing on, coming off, running after them and the one cheer after a fight are heard.
- **A line said under a typed one must end before the next line starts** (`UI/Radio/speak` stops it): fit its pace to the gap.
- **What lands where the game has a landing already gets no second one** ("I don't like how c adds a landing sound of its
  own"): the flask flies, then only the LAB's potion lands.
- **A sound on a part that is swapped out in mid air is cut**: hang it on the wearer's torso.

### The upgrade pod's vases (`Review/PodVases/`, 13 files on 55 lines shipped in one round)

`Events/PodVase<What>`, played by `upgradePodShow`'s `vaseSound`; the opening is the stall's own (above). Suggestions picked but two, which were mixes made on the page: the reroll is the die
thrown over the whirl (no clicks), a vase stopping is metal and glass over the latch. The cards' `DealPod` and `UpgradePick/Hover` left the bank with them.

- **A run of three is one recording at three pitches, a bag a step** (`PodVaseLight1` to `3`): one upload, and each step still rolls its takes.
- **Two of a thing in one frame are one sound** (0.05 s, `SOUND_GAP`): the two vases that go back in, and come up again, do it together.
- **A sound that builds under a held key goes with the key** (0.08 s), and is at its fullest as the hold ends, not at the blow after it: there the reward was on top of it.
- **A round is checked in the whole mix before it goes out** (`check_mix.py`): the vases coming up were 6 dB under the doors slamming, the press 13 under the reward.

### A potion drunk at the stall (`Review/PotionDrink/`, 45 takes on 23 files shipped in one round)

`Stall/Drink<Moment>`, played by `Cues.Drink` from the drink's own beats (`Drink.OnBeat`); an ally's is 4 dB under. All suggestions picked but one: the
lips leaving the bottle with a breath (C) over the lips alone. "Everything together" won every moment but the bite (teeth, then a creak).

- **A thing with a sound for each beat drops the general one**: the stall's `Bought` (coins) no longer plays on a free potion.
- **A cue that builds has a beat of its own before its blow** (`Swell`, 0.2 s before `Power`).
- **What bounces is told by its material**: cork, wood and felt, or metal, stone and bone (`HEAVY`).

### The match's potions and souls (`Review/MatchMutation/`, shipped)

- **The potions' card plays the drink itself** (`PotionCard.AddSounds`, 2026-12-26): the stall's `DrinkPop` and `DrinkGulp1` to
  `3`, `uiSounds`' reward by rarity as the light strikes, a `Throw` as each is tossed. The old banner's one cue is retired.
- **The souls' count is a bag, not a climb**: the picked takes play as authored. (A number on a screen climbs: "One thing
  happening, one sound".)
- zapsplat's `Attach_Single_Block_Base` 1 and 4 rattle (many clicks); 2, 3 and 5 are one click.
- **A HUD moment driven by the server is filmed whole**: rur's loopback runs the real controller while a harness fires
  its real Blink events (`tools/uimatt/MatchMutation.story.luau` and `.harness.luau`).

### The Eye Book (`Review/EyeBook/`, set F shipped)

- **A spell has no gun sound**: WeaponController plays none of `TGun.Sound` for a spell; its controller plays its own
  (`Sounds.Guns.EyeBook`).
- **Film a weapon on its own beats**: the effect's preview scene with the game's cadence and a `BEAT <name>|<x,y,z>`
  print on every beat. The preview's `EmitHit` / `EmitKill` play nothing: call `PlayHit` / `PlayDeath` too, or the
  film has no hit and kill bed.
- **Once shipped, the film logs the shipped cues**: a review's bed skips the cues it reviews.
- **A take cut for a stream dies away, never fades at the end**: held for the hit, then falling evenly to -42 dB
  (`decayed`), ending 30 dB and more under.
- **A cue on a scheduled beat can lead it** (a burst 0.3 s after landing, known at the cast); a moment the player
  decides cannot.
- **Guns N Goblins' magic is Gamemaster's**: its fireball explosion's HIT is `fireball_blast_projectile_spell`; its
  grenades are in no library folder (Gamemaster's `explosion_small` 01, 03, 04 measure like them); its LargeExplosion is
  `explosion_large_08`.

### The Rocket Launcher (`Review/RocketLauncher/`, shipped)

- **A shot that flies is filmed with its flight**: the scene prints `FLY <from>|<to>|<seconds>` and the mixer moves the
  flight's sound along it, cut on the blast. Stand crowds 40 studs apart.
- **A second launch laid under a first lands its own hit again** ("a sound after the launch, like a punch"): envelope
  each layer to find the one that hits late before taking any out.
- **"The start is too loud" at the same loudness was its balance**: brighter over 2 kHz, lighter under 150 Hz. Compare
  a start's bands, not only its level, against the liked one.
- **A layer the user liked keeps its own tail** ("cutted out, leave the explosion echo and trail").
- **A bag built from layers cycles each layer on its own** (launch `i % 3`, burst `i % 2`): check the first 0.15 s of
  every pair.
- **`alike.py` reads high for a take with a lead**: one sound to the ear.
- **The picks together can clip where each round did not**: such videos take their own gain and compare only with
  each other.
- **A flight in the game**: `PlayWorldNamed` returns the Sound on its own Attachment, which `gunFx` moves and fades; a
  stopped Sound never fires `Ended`, so the fade destroys the Attachment itself.
- The library has no rocket in flight; the pick layers ESM's `missile_launch_blast_distorted_launch_heavy_bass`, Mecha's
  `FLYBY` and ESM Fantasy's `Felflame`.

### The Grenade Launcher (`Review/GrenadeLauncher/`, all d shipped)

- **A lob is filmed along its arc**: the scene prints `ARC <seconds>|<p>;<p>;...`.
- **Measure a source's bands before choosing it for a whoosh**: Gamemaster's `fan_spin_whoosh_*`, `whoosh_low_deep_*`,
  `whoosh_swish_med_*` are 98-100% under 150 Hz (a rumble a phone barely plays); `whoosh_weapon_spin_*`,
  `whoosh_slow_deep` 02, 03, 08, 09, 11, 12 and `bullet_flyby_designed_*` carry the swish.
- **A bounce says it is about to blow**: a burning fuse loop under the clink.

### The crit (`Review/Crit/`, B shipped)

- **A crit rides a gunshot, so it sits over a kill (-12).**
- **A crit rolls on every shot**: judge it on a minigun's stream as well as a pistol.
- **Glass transients hit a take's peak limit before its body is up**: write takes low and let Volume raise them.

### The Spatula (`Review/Spatula/`, shipped)

- **Round 1 reused the bank and lost three moments to it** ("you're reusing some sounds we are already using"): the
  rule in "This repo's bank and review pipeline". Round 2 drew only from untouched families and every moment was picked.
- **A layer cut short under a mix faded again snaps** ("cuts in a snap"): ship each layer whole, trim the mix only where
  it has fallen 55 dB under its peak (`ship_picks.trimmed`).
- **A recording that rebounds is two hits**: lay layers by their peaks (`make_round1.on_peak`) and read each take for a
  second peak within 6 dB.
- **A sound on a contact is decided at the press**: asked at the crossing, the server's kill had already taken the body.

### The Poison Flask (`Review/PoisonFlask/`, all d shipped)

- **Sound rounds built at the same time split the library first** (the rule in the pipeline section).
- **The effect can change under a round**: film from the effect as it is now and ask the effects session what changed.
- **Liquids land twice** (falling back 0.15-0.32 s later; a smash's pieces crash again): `lands_once` reads a take.
- **A helper loaded by path keeps its own film**: set its `FILM`, `CAMERA`, `TARGET` right after loading it.
- **An effect module stays silent; its controller plays from hooks** (`flaskFx` hands `FlaskController` what a sound
  needs), so ror previews run with no bank.

**The big throw** (`Review/BigPotion/`, 21 files shipped in one round, 2026-12-23: "everything together" for all four):
`ReadyBig`, `ThrowBig`, `BreakBig<Potion>` and `PuddleBig<Potion>`, each over the small flask's own cue; the shop's Witch show
plays all but the first.

- **A cue that says "the next one is big" climbs**: the glass and the liquid's slap are where the hand stops, not where it
  grabs; at the start they made it fall from 2,000 to 450 Hz, a failure.
- **Five of a kind under one blast sound alike**: the potion's own is 5 dB over the blast it shares (`check.py`).
- **A puddle's sound comes up as the break dies away**, or its best part is under it.

**Still open: the small potions'**, each playing the poison's bag: a layer on its break and its puddle. The smog's takes are 4 s
and the puddle lies 3.

### The Laser Cannon (`Review/LaserCannon/`, shipped)

- **A beam is not a stream of shots**: ticks every 0.1 s with a gun sound are a machine gun. Its data has no `Sound`;
  `laserFx` plays what it draws (lights, on, burns, lands, lets go).
- **A laser loop can be made from a one-shot's steady middle**, its end crossfaded into its start, passing
  `sfx-inspect --loop` (`make_round1.loop`). The pick was ESM's deep energy beam.
- **A recognisable recording under a beam goes lower, not out** ("a frying pan": 3 dB under).
- **Film beats come from the effect's own clock**: compare the scene's beat with the cue the module logs.

### The Lightning Staff (`Review/LightningStaff/`, shipped)

- **A weapon's round starts from designed game sounds, never recordings of the real thing.** A stun gun, flint sparks,
  radio static and a recorded storm were sent back whole: "The sounds don't go with our style." Designed arc impacts,
  lightning casts, crystal impacts and magic hits, each a hit held a beat and dying away, were picked. The idle
  crackle stays silent.
- **A recording can be a layer under a designed head**: real thunder under a designed boom, asked for by the user.
- **A moment in the same frame as another is one cue**: the cast carries the hit.
- **A probe through `execute_luau` gets its own module copies**: use a LocalScript in the playtest's PlayerScripts.

### The Whip (`Review/Whip/`, set G shipped)

- **The library's folder of the thing itself is used whole** ("you literally have whip sounds here and you didn't used
  them"): all ten whooshes and five cracks, each its own recording. Say which takes also play elsewhere; never let the
  alike rule cut a real pack to one take.
- **A cracking weapon is judged by its 0.1 s level**, not the held one (a crack is over in 0.1 s).
- **A throw played at the press can rise into a hit it knows is coming** (`CRACK_AFTER`).

### The Dice Cup (`Review/DiceCup/`, shipped)

The idle clatter had no pick and is silent.

- **A weapon of a real object takes the object's own sound as its material** (Kenney's Casino Audio, CC0, for the
  dice), designed hits over it. The user picked the juiced (layered) set for most moments.
- **Film the beats off the effect's own clock by patching a copy** (`patch_fx.py` puts a `BEAT` print after each burst;
  a missing anchor stops it, so a changed effect is caught).
- **A blow known in advance carries its own swell**: its tail reversed, ending on the hit (never a rise placed at the
  take's start: it left a hole before the hit).
- **One cue a face, levelled up the ladder** (`Blow1` to `Blow6`, -18 to -10.5); the tick and lock pitched 5% a face.
- **A source almost all over 10 kHz is no candidate** (ring pickups, magical bells: hiss).
- **A sound that softens with what it voices takes a pooled volume scale** (`PlayPooledRandom`'s `volumeScale`).

### The Electric Guitar (`Review/ElectricGuitar/`, shipped)

- **A weapon whose motion already changes can play music**: four chords, one bag each, a held trigger plays a riff and
  the pyro resolves it; a strum chokes the last chord's ring (`Client/Utils/guitarSounds`).
- **A pack of the thing in no key is matched, not dropped**: takes moved onto the riff, missing chords synthesized
  (`guitar.py`) to the pack's measured spectrum.
- **"The takes are too different" is read with `alike`.**
- **Fire sources are mostly sub** (90-99% under 150 Hz): cut under 110-160 Hz.

### The Hand Crossbow (`Review/HandCrossbow/`, set D shipped)

- **A beep repeated fast never overlaps**: a fuse beat within 5 frames (0.083 s) of the last is not played at all,
  "like the coins" (`crossbowSounds.Tune.TICK_GAP`). Film the gap too.
- **A blow whose take leads into it is told early**: `boltFx` calls `OnBlowDue` its lead before the blow.
- **A rise that ends on a hit can end at its top** when the hit always lands there (small under a loud blow).
- **A layer cut through an FFT keeps ringing to its end**: fade every blow down to its end.
- **The thing's own folders, whole** (crossbow, bow and arrow impacts), a take another cue ships still left out.

### The Tyrant set's tricks (`Review/TyrantSet/`, set D shipped)

- **A boss's equipment is the boss's sounds at a player's size** ("you can base off the trex sounds"): its files
  1.15-1.36x as fast, the space cut short; every added layer is fresh.
- **A sub-heavy hit needs midrange to read on a phone, and adding it does not make it louder**: measure the first
  150 ms, not the whole take.
- **Time a body's cue to its pose's timeline.** A trick's cue on a moving body rides it (`Local.PlayOn`).

### The Double Axe (`Review/DoubleAxe/`, shipped)

- **A giant's weapon is the pack's own weapon, slowed**: "The sounds don't represent the 'giant' of the double axe, you
  have sounds for axes and heavy impacts already on Forge & Fantasy". Played slower (swing 0.8, bite 0.85), shipped
  files were used by the user's word.
- **"Acute like glass or prizes"** is gems, glass, an anvil's ring, metal clashes, stones on a pile: a ground slam is
  built as the T-Rex's stomp was, with none of those.
- **Too slowed and deep is a direction too**: offer a ladder of depth, not one extreme (picked: blow 0.85, rumble cut
  under 110 Hz, top open to 6 kHz).
- **A big rise cut at full level on the hit it leads into snaps, even under the hit** ("snaps cut the sound at the
  final"): every layer runs on past the impact and dies away.
- **Effort is a rope under load** (the user's pointer to BeACastleLord's ChargeDrawStress).
- **A combo's build is heard as bags by step** (`Swing1` to `Swing4`: a dB louder and 2% deeper each).
- **Offer the film without the crowd** beside the crowd's.
- **A melee weapon's swing is its shot, levelled with the guns'**: swings at -19.5 to -16.5 were barely heard; raised to
  -14.5 to -11.5 (2026-12-08).
- **A probe counting `Played` on world clones counts none**: count Sounds added under Workspace instead.

### The Phylactery's Soul Jar (`Review/Phylactery/`, shipped)

- **A trick filmed with no game sounds gets the game's bed laid by the round** (a kill on every death, a hit on every
  strike).
- **A count can climb as bags by step, offered beside a flat one**: the user took the flat one.
- **A recording that stops short ships faded** (any take ending within 35 dB of its peak gets an 80 ms fade).

### The Trophy Belt (`Review/TrophyBelt/`, set d shipped)

- **A reward that comes in a run climbs**: the hang's chime steps up a major pentatonic run, one bag a step
  (`Hang<index>`).
- **"Cut out in a snap at the final" is a fade on sound still ringing**: the take's last half falls evenly to silence.
  Check the fall rate, not only the end level.
- **A frequent cue's bag is tightened before it is offered**: takes whose every pair measures under 4
  (`PaidGuns/alike.py`), topped up with copies 3% slower and faster.
- **A cue played with another is shaped for the pair**: one carries the punch and body, the other the detail on top.
- **Families split by word** between rounds built the same day. Celery snapping is the bone (the foley trick).

### The Minotaur class (`Review/Minotaur/`, 15 cues shipped)

Judged on the class's own effect films (`film.sh`: `film/scene.luau` runs the effect session's preview unchanged,
wrapping its fx modules to print each cue).

- **A note with no moment's name is placed by its take numbers before anything is built**: a note read as the Horns'
  was the Ghost Axe's jumps (the only bag of four). When more than one moment could match, ask.
- **A liked part of a take ships in every take of the bag**: find which layer each take was built on, measure the liked
  element in every take and carry that one file through the bag.
- **"More impactful" at one level is the first 150 ms's midrange** (27% at 150 Hz-2 kHz against 7-11%): even it by
  that band (`make_round2.mid_to`), never by level alone.
- **A player's ability takes the Spider Queen's room, not the T-Rex's**: the T-Rex's hall on a player's roar was "too
  much echo / reverb". When a request names the T-Rex's reverb, start the ladder there and offer the hall at most as
  its top.
- **"Cartoonish" in a body hit is a blop: a pitch rung by the hit** (`Review/Minotaur/blop.py`: 15-24 dB over its band
  is a blop, 6-13 is not). Measure a body layer alone.
- **A class's cues on its body are clones under the part**: `PlayNamedOnPart` slips past a probe wrapping
  `PlayWorldSound`; watch `Workspace.DescendantAdded` for Sounds by bank name. A move the caster's own client drives
  is measured in a real match or by the keys, not by firing `Abilities.Cast` from a probe.
- **A recording of a throw hits late**: play it from its hit (`from_peak`).
- **The Ghost Axe's jumps climb**: each jump's ring grows from 6 dB under the pop to even, 4 dB a jump, and deepens
  (speeds 1.06 / 1 / 0.92), as the user asked ("I Like x, but make it with the w pitch drops").

### The Stampede's feet (`Review/Stampede/`, c shipped in one round)

The Minotaur bundle's run. The user asked for "a heavier pitch" and took the heaviest of three on the movement's film:
the floor's own step at 0.72 of its speed and 1.45 times as loud, a soft body (FilmCow's soft thuds at 0.7) and a low
thump (its distant thumps) baked together as `Footsteps.Hoof.Stomp`, and a snort (`Hoof.Snort`).

- **Two low layers landing together can cancel**: seven of the eight baked takes were stronger with one layer turned over, five of
  them twice as loud. Lay each pair both ways and keep the louder (`ship_picks.py`).
- **In the game, the user: "the snort ... was pretty low", and of the steps, "I don't know if I can tell the sound of
  its footsteps are like 'c'"** (2026-12-16). Measured as played (body level with Volume, `Pistol/levels.py`): the snort
  sat 12 dB under the bull's floor step it plays with and 10 under the Minotaur's Rip, and fades from 5 studs where the
  class's own cues fade from 40; the hoof layer that makes c sat 2.5 dB under the pitched floor step, low thumps that
  read weaker still. The stomp went up 5 dB (now 2.5 over the step), the snort 12 (level with it): a layer that carries
  the pick leads what it is laid over, and a small cue is levelled against what it plays beside, never against the film
  alone.

### The Lich class (`Review/Lich/`, 30 cues shipped)

- **A film shot from `--start` logs events from the scene's start**: move them into film time.
- **Recorded foley as the base was "bad"**: celery bones, bricks, a gas stove, real thunder and church bells were "too
  realistic" again, and cutting the low end for phones made the giants thin. The user named the references: the
  Minotaur's blows for terrain and explosions, the Laser and Orbital Cannons for lasers, the bosses for anything giant.
  **A new class or creature starts from the shipped cues of its kind**: measure them (attack, bands, length) and build
  on their recipes and families.
- **A reference opens its family, not its files** (the source rule in the pipeline section).
- **A bag's takes are one sound** ("You make the takes differ too much from each other"): build one take and copy it
  3% slower and faster, lined up on its peak (`make_round4.py` `copies`); render the takes in a row.
- **A take's last 40% is its fade**: a wind-up peaking near its end lost the peak and read as rising. Give a lead-in
  tail past its peak (at least 0.6 of its lead), ringing on under the blow.
- **"Like the Minotaur's slam" is a shape: a blow that lands at once** (within 3 dB of peak in 5-10 ms, peak 0.06-0.10 s
  in, within 20 dB for 0.4-0.6 s). A rumble or boom is a plateau: cut each layer from where it first comes within 3 dB
  of its top, give it a hit's decay (`make_round5.py` `epk`, `fe`), and measure beside the reference's file.
- **A reference family can be wholly shipped**: use the sibling in the least related cue, name it, and offer an open
  alternative beside it.
- **A giant's slam took the deep end of the ladder** ("deeper and slower with a little of reverb"): 0.75 speed with a
  1.8 s space 15 dB under, slowed only, never low-passed. A player's giant sits deeper and roomier than the Minotaur's
  own blows.
- **A layer cut from a longer recording ends where it first dies away, never at a fixed length**: a cut whose fade
  reached only 42 dB under let the recording's next event back in ("a sound at the final when all the sound was
  already silent"). Cut with `make_round2.py`'s `quiet_end(s, after)` and run `tools/sounds/late_swell.py` before
  offering a round (it flags a take climbing 15 dB or more after its peak). A flag that is the sound's own (a storm's
  next roll) is said in the README.

### Corpse Lance's ring (`Review/LanceRing/`, 2 cues shipped: both a, round 2)

Two moments the ring added to the cast (VFX.md 67): the ring bursting out round the Lich (`LanceRing`, -10) and a bone
lance up through a body (`LanceSpear`, -14), on the class's own film with the bank's Lance cues round them. Picked: a
stone grinding open over a deep thump and a dark swell, and a wet stab (each one upload, its bag the file at 0.97 and 1.03).

- **Round 1 went out on a page of my own and came back** ("The html is nowhere near how the other html pages for sounds
  are"), as the Toad Ride's three films did: **every round, the first included, is on the house page** (`make_round2.py`
  there is the Toad Ride's builder for one thing on one film, with the game's own sounds under it as the Colossus's).

- **Ten things landing within 0.05 s are one sound**: the spears are voiced once a caster each 0.15 s (the kind played
  four borrowed cues in that time).
- **Small hits built from recordings sit an octave over the class's own**: the spears came out at 1,160 and 1,760 Hz
  against the shipped spike hit's 472. Measure the centre beside the shipped cue of its kind before offering.
- **This machine's ffmpeg spins for ever encoding mono AAC at 192k** (2026-12-17, no CPU limit, no error: `-b:a 128k` is
  instant). A film mux that never ends is that, not the disk or Python.

### The Witch class (`Review/Witch/`, 26 cues shipped)

- **ror sets `Context.Seconds` to the film's length**, over `--context`: pass a duration under another name.
- **Recorded foley holds air** (30-70% over 6.5 kHz against 1-8% for shipped hits): low-pass only those layers.
- **"Too retro"**: Gamemaster's `twinkle_glitter_*` ("that twinkle seems to be in other sounds"), its
  `potion_bubble_effect_brew`, zapsplat's "multimedia game designed" bubble pops.
- **A placed thing sounds for as long as it stands** (the Cauldron's loop), and **a mount that hushes its rider's
  footsteps replaces them** ("the player doesn't have footsteps with the broom").
- **An ending dies away over a second or two**, never "finishes in a snap".
- **A loop heard all the time is long, and follows the motion**: a 2.6 s hover loop's "start and finish" were "really
  noticeable". Games use 30 s and more of steady material, layers of different lengths, Volume and PlaybackSpeed from
  the speed. Check a seam with `sfx-inspect --loop`; Gamemaster's `wind_general_*_loop` (24-33 s) are seamless as
  authored. A short slice of a moving thing looped warbles.
- **A cue played every second for ten is a bag of different takes**: the one-sound rule is for a move's repeats, not a
  pulse that is the thing itself.
- **A pack's "object" recordings can carry a voice**: 344 Audio's broom fly-bys are a witch laughing ("the little
  laughter", "without voices"). Measure voice before using a character pack's object sound: a 50 ms frame within 25 dB
  of the peak is voiced when its 150-4000 Hz band repeats at 150-700 Hz with correlation over 0.6 (the README, round
  5's answer).
- **A phrase for a move is as long as the move** (0.5-0.7 s for a 0.57 s call); the user then took no voice at all.
- **A mount's moving sound is a loop by speed, never footstep-rhythm cues** ("the broom has no steps"). The broom's turn
  swoosh (`BroomTurn`) was taken out on 2026-12-09 at the user's word: the hover loop alone.
- **Wiring a loop**: `AbilityController/Cues.Loop(name, parent)` clones the Looped Sound under what it follows and
  `Cues.FadeOut(sound, seconds, holder)` stops it over the thing's exit, never a cut. A loop following motion writes
  Volume and PlaybackSpeed only when its share moves (`Kinds/MidnightRide` `HOVER_WRITE_STEP`).
- **Checking a class's wiring in the Lobby**: `PreloadAsync` over the cues from the Client, a
  `workspace.DescendantAdded` watcher logging Sounds by bank name while the keys play the moves (at a range booth,
  `RangeCore.BOOTHS[1]`), and a loop's Volume and speed read standing, walking and after.

### The Harpoon Gun (`Review/HarpoonGun/`, all d shipped)

- **Ask for the thing's own recordings before building the round**: zapsplat's fishing reel, tape measure and metal
  cable packs are the gun's moving parts (slowed a fifth or more to read big). Only the shot is a designed stand-in.
- **A cue that lasts as long as something does is a Sound of its own, cut there**, for the harpoon it belongs to (the
  fx module hands its handle with each hook).
- **A recording that lands again later is cut to its first hit** under a layer it does not lead (`late_swell.py` finds
  it).
- Checked by a Lobby probe and `PreloadAsync`; not heard there.

### The Skull Staff (`Review/SkullStaff/`, 10 cues shipped)

- **A toy's clack is two strikes** (chattering teeth bounce 36-40 ms apart): a bite takes one strike, cut at the
  quietest 2 ms between them, then slowed. Measure a 1 ms envelope of any object recording used as a single hit.
- **A pattern-only refusal is checked by hand, then allowed by name** (`ALLOW`).
- **"Underwhelming for a mythic" was level first**: casts held 3-4 dB under the Double Axe. Measure a weapon's film
  against the shipped weapon of its rarity before its first round.
- Wired as the Harpoon Gun is: `skullFx` calls hooks, `Client/Utils/skullSounds` plays the bank. Gulp only happens in a
  match.

### The Flare Gun (`Review/FlareGun/`, all d shipped)

- **A thing with no recording is built from its nearest neighbours**: the burn is a gas vent's hiss made to sputter
  (level jumping every 25-70 ms), a lighter fluttering, frying and scattered sparks. The shots are OGsoundFX's designed
  flare gun shots.
- **Loops are layered from the same start, never by their peaks** (lining up peaks moves the seam and lengthens it).
- **Every take ends where it has died away** ("some end in a snap"): each take's last 20 ms 55 dB under its peak
  (`make_round2.clean_end`).
- **A loop that dies with its thing fades as the square of its level** (`flareSounds.Lit`): a straight fade snapped.
- **"The takes are too different" can be their lengths**: one length, one shape, a few percent faster or slower.
- **The juiced d is a starting point, not a rule**: the user took d but asked for its sparks gone and the gas lower.
- **Fire is many at once**: no leap or ignite within 0.083 s of the last, a caught fire 4 dB under a passed one, at
  most four burns, one flames loop moving to the nearest burning body.
- The leaps, ignites and flames were not played in Studio (the range deals no burn): checked by code and film only.

### The Gargoyle class (`Review/Gargoyle/`, 22 cues shipped)

- **A placed thing the size of a giant is judged against the giant cues** (first 150 ms midrange 15-44%, `mid_to`).
- **A lead-in cut from a long rise starts at its plateau** and never swells: fade it in from 24 dB under (`swell`).
- **A review film shows one of a thing that comes in numbers** ("it's confusing hearing the two at the same time"):
  film one, close, and leave the many-at-once mix to the game's caps.
- **Recorded stone sliding on stone reads as furniture dragged** ("sounds like moving a sofa"): never in a call or a
  body's shake.
- **A band split by FFT pads first** (one FFT wraps ringing round to the take's end).
- **Every wingbeat is heard, on the wing** ("there is no sound for every flap of its wings or movement changes"): a cue
  on each downstroke of whatever clip plays, read off the clips' maths (`GargoyleCore.FLAPS`, `statueFx`'s `stepFlaps`),
  and a cue where movement changes. When a flying clip changes, read `garg_clips.py beats` again (Animations.md 44).
- **No sound where nothing is seen**: a groan on a still beat played "after everything has already passed". Take the
  cue out of the code, not just the bank.
- **A call is a swell, not a hit** ("like an explosion"): its rise (30 dB under its peak to its peak) over 0.3 s.
- **"Hollow" is a ring at one pitch** (`Review/Gargoyle/hollow.py`): knocked rocks ring 15-23 dB over their band
  ("hollow wood being punched", "doesn't sound like stone"). Stone is a dry crack, mostly noise (bullets into concrete,
  bricks on gravel). When a moment comes back twice, offer a dozen in one numbered video (`make_round5.py`).
- **The player's flight reuses the statue's wings, on the way DOWN** ("the same sounds the gargoyle uses for the wings
  and flight"; "the sounds and effects don't happen when the swing goes down"). `Passives/StoneHeart`'s client plays
  `StatueFlap` on each beat's Flap, `StatueLeap` on a hard stroke (Surge), `StatueBrake` on a landing or stop.
  - **A stroke's sound is told by its own attack before the stroke is fastest AS DRAWN**: the wings are drawn behind the
    beat on springs (`Wingbeat`'s FAST, SHOWN_LAG, FLAP_LEAD). Measure where the drawn motion is fastest, never on the
    driving clock. Procedure in Architecture.md (the Gargoyle's).
  - A hop's and a push's sound is their hard stroke's, not played at the hop.
  - A round for the flight (`make_flight1.py`, `flight1/preview/`) offered lighter new wings; the user kept the statue's
    ("Get A"). The statue's wings are 76-89% under 150 Hz.
  - **Open: a wing pack is the library's gap** (23 wing files, no leather, tarp or umbrella). The recipe for a skin
    wing: a leather or rubber snap (the skin going taut), a large sheet or tarp for the body, a whoosh with its mids
    out, a low single-flap sweetener, aligned as one flap; hover beats drop the snap and whoomph; about ten variations.
    Candidates: Bonson's WINGS (A Sound Effect: a designed gargoyle set, dragons in four sizes, 1,240 dry flaps),
    Systematic Sound's Wings In Motion 01.

### The Freeze Ray (`Review/FreezeRay/`, 7 cues shipped)

- **A moment within 60 ms of another is carried by it**: the shot carries the crack; no Crack cue.
- **A charge ends drawn in** (falling 26 dB over its last 0.09 s), so the boom lands out of a breath.
- **A layer laid "under" can vanish by where it is cut, not its level**: a power-down unheard at 8, 3 and 0 dB under had
  been cut from its loudest 5 ms, keeping only its dull low end. Trace a layer's level and brightness over time in the
  take as built before raising it.
- **A glittering beam over an ice blast takes the ice** ("the beam takes all the ice / frost sounds"): shipped without.
- Freeze, thaw, shatter and shard were driven on dummy ids in the Lobby; not heard there, not in a match.

### The Shark Launcher (`Review/SharkLauncher/`, 9 cues shipped)

- **A sound follows how big the thing is**: the dive's Volume and speed follow `SharkCore.Power` and a depth layer
  swells in past 1.0.
- **"Acute" is high-pitched, measured as the spectral centroid of the first 150 ms**: snarls at 2.3-4.9 kHz were sent
  back ("they don't need acute sounds"), a roar starting at 3.1 kHz "too acute the first part"; the pick starts at 1.7.
  **"Like underwater" is a voice with no air**: 0.01-0.03 of the spectrum over 4 kHz; the pick holds 0.16. Score both
  before offering a creature's voice.
- **A normal thing can stay silent while its big version speaks** (only the giant snarls, at 0.8).
- **A loop that rides a moving thing** is a Looped Sound on an Attachment moved each Step, started at a random point of
  a 20 s loop, faded by its own Volume; a voice on the same holder is let go after a cap (an asset that never loads
  never ends).
- Bites on the way and the depth layer were not played in Studio.

### The Boulder (`Review/Boulder/`, 15 cues shipped)

`boulderFx` calls one hook, `OnCue(cue, at, stage, part)`; `Client/Utils/boulderSounds` plays the bank on it.

- **The library's rock is spent** (Gargoyle, Minotaur, Double Axe): stone came from zapsplat's `Bricks/` and ESM Fantasy
  Game's stone, earth, lava and meteor sets; `hollow.py` kept FilmCow's rocks out.
- **A "well done" sound must not fall in pitch.** Snap was sent back three times (designed stone "not satisfying", a
  shield deflect "underwhelming", power-ups "too retroish", a jump-start drop "good but sounds like something bad", its
  brightness falling 1.7 to 0.6 kHz like a power failing). Taken: the drop's first 0.3 s cut before the fall, with a
  magic rise climbing out of it. For a reward, trace each layer's brightness over time and keep what holds or climbs.
- **"Missed" reads as a game's "no", not as material**: a designed low deny, a glass smash with an error tone, a spark
  that fails to catch.
- **"Like the Fireball" is a pointer to its recipe**: its family's unshipped siblings, allowed by name.
- Not heard in the Lobby, not played in a match.

### The Mandrake class (`Review/BogMonster/`, 33 cues shipped)

- **A film plays what the kind lets through**: the film wrapper applies the kind's own gaps (`SpitterPod`'s
  `CUE_GAPS`) from the film's camera, or the review hears a rattle the game never plays.
- **A reward's layers are traced before the round** (the level-up first fell 3.4 to 0.6 kHz): only layers that hold or
  climb.
- **A whole-round preview names its sounds by their folders** ("difficult to match"): a label is the folder it names, a
  pick reads `<Cue>: picked (d)` (`make_round2.labels_for`).
- **A thing in the world is voiced by its own material, never a game's reward**: a "positive warm" plant impact was
  "like a slot machine", chimes "like an agreement in a UI rather than something in the world". A world reward climbs
  by its material (a stalk's creak, then its leaves bursting brighter).
- **"I need variance to choose from"**: for a moment sent back once, offer a row of versions each from its own source
  family in a numbered film (`make_round4.py`), the game's own shipped sounds allowed ("you are not prohibited from
  giving me something that were already in the game", 2026-12-09).

### The Frog Launcher (`Review/FrogLauncher/`, 12 cues shipped)

- **A quiet loop under busy hits is not heard** ("I didn't even hear it"): the frog has no flight loop. A loop earns
  its place on one long flight.
- **"Too different takes" is answered with one sound** and copies 1.5-3% slower and faster.
- **A merge asked for is laid on the leader's peak, the rest a few dB under**; a "remix" is a row of leads, balances
  and offsets, each at the moment's level.
- Not heard in the Lobby.

### The treasure bodies and the match's Gems (`Review/Treasure/`, 10 cues shipped; their arrival is `Review/EventStart/`'s)

- **The juiced version won everywhere it was offered** (eight of eight moments were d). Start a loot or reward round
  from layers: a note or hit, its material, and a soft weight under it.
- **A jackpot in the world is a blast, never a tune or a payout**: a slot machine's win jingle and a coin payout pouring
  out were both rejected. The low designed thud was "good, but needs more", and the more it took went **far under it**:
  a coin burst set level with it by the body metric hid it ("the 'a' is almost non hearable"), 9 dB further down was the
  pick. A bright layer at the same K-weighted body as a sub-heavy lead swamps it: a lead that is mostly sub keeps its
  layers well under, offered as a row of balances.
- **"Lost" is a designed drop, never a fail jingle or a power down**, and coins falling read as "a payout rather than
  'coins gone'". The pick: the designed drop leading, the body tunnelling off (rocks muffled under the floor, fading)
  and its coins sinking away (muffled, slowed, fading) far under it.
- **Gems are their own material** (glass, crystal, a bell ping, beads under 5 kHz), and a run of them climbs 0.03 a
  landing, three times the coins' climb.

### The Cursed Totem (`Review/Totem/`, 11 cues shipped: every d)

- **An event lives between its blows**: the totem's six hooks became eleven moments. The warning's call, a loop while
  it stands, its breath before each raise, its own stone hit (`TEnemy.Sounds.Hit` replaces the zombies' flesh hit on a
  thing that is not flesh) and the curse let out of each monster it raised.
- **A loop follows what the eye follows**: the standing loop's Volume and pitch rise with the glow's charge toward a
  raise (`EventsController.Totem`'s `HUM_SWELL`, `HUM_RISE`), and it fades over the sink rather than stopping.
- **A sharp take is held by its peak, not its body**: a glass shatter at a blast's body level peaked 9.6 dB over full
  scale, so it plays under its body target (`make_round1.py`'s `PEAK_CAP_DB`). Say so in its folder.
- **The juiced version won every moment again** (the treasure round: eight of eight; here eleven of eleven, picked in
  one round). Start an event's round from layers: a designed lead, the thing's own material and the creature's voice.
- **Sub-only sources leave a phone silent**: three first picks (a deep crack, a shadow puff, a fire blow-down) were
  90-99% under 150 Hz and were replaced before the round went out. Check `bands` in `--measure` for every lead.

### The treasure hunt (`Review/Hunt/`, 12 cues shipped in four rounds)

- **The juiced version won again**: nine of ten moments d (the tenth a plain dull puff for a quiet "too far"); the
  chest's notch was a merge of two plain ones (c and a), not the juiced one. An event's round starts from layers.
- **Every motion of an event's thing gets its sound**: after the mounds' sink, "it also needs a sound for when the
  chest sinks". List each thing's every motion (rise, hit, step, open, sink) before a round, not only the hooks wired.
- **A reveal plays when the thing is seen, not when the code first knows it**: a chest told at the first blow-off
  "plays just after the first pile on the top is taken out which is really fast". The server now tells it half dug
  (`EventsService/Kinds/Hunt`'s `REVEAL_STAGE`), light and sound together.
- **A sound sent back for its motion may be the motion's fault**: the sink ("too smooth how it disappears") was redrawn
  first (trembling, then shaking its way slowly down, `huntPieces`' `SINK_*`), and its candidates cut to the new
  motion with their level shaking on the same kind of noise the mound shakes on.
- **A climb tells progress**: each step of a dig and each notch of the chest plays 6% higher than the last
  (`EventsController.Hunt`'s `STAGE_CLIMB`), as the coins climb.
- Rounds built side by side (the meteor shower's) split families by word first: this one took dirt, digging, wooden
  chests and treasure-reveal magic.

### The chests by rarity (`Review/Chests/`, 36 takes shipped)

- **A tier's sound holds the one under it and adds to it**: four sets, each one voice up the four chests (wood and
  magic, impact, treasure, juiced), so every step up is heard as more. The Wooden's opening stays today's
  `HuntChestOpen` as the base of every opening, each tier 1 dB louder and longer.
- **A rattle is a knock a lid landing, not a bed**: the chest's knocks speed up (7 to 10 a second) and vary, so a baked
  rattle cannot follow them. The film logs each knock from the real `huntPieces` and plays the knock 0.55 of a knock
  after its strike, swelling with the build.
- **A sent-back cue is heard at one level before it is stepped by tier** (the user: "Before changing the level for
  each one just let me hear the sound"): round 2's knocks are one bag at one level on every chest.
- **A tier ladder grows out of the cue the user likes, never replaces it**: the Wooden's shipped `HuntRattle` was "really
  good" and round 1's Legendary build (a designed swell) "just air". Round 2 rebuilds the rattle by its own code at each
  chest's length (it matches the shipped file at 1.3 s) and adds loot and a heavier box on top.
- **A layer of motion starts with the motion**: the box rattle under the builds played from the moment the chest came
  up, though it only starts shaking 0.55-0.7 s later ("you didn't take off the box rattle from the start"). A layer
  that voices one motion is silent until that motion starts, not merely faded.
- **A recording cut for a layer starts mid-motion, not on a hit's tail**: the box rattle under the builds opened on the
  tail of its file's loudest hit, "a little box movement on the start". Cut a layer from inside a steady stretch
  (measured by time, not read off a printed envelope) and swell it in from 30 dB under.
- **A payoff has one attack**: "the little sound after the pop" was every layer's own second hit (a magic puff's
  at 0.17 s, a chord's re-strike, a boom's late hit, coins and ice in rows), not one layer laid late. Check the whole
  take and each layer (`make_round3.py`'s `late_attacks`: a 4 dB jump within 30 dB of the peak) and cut a layer before
  its second hit.
- **A layer 8 dB under is not heard as a step up**: round 2's builds "all the same" had their additions 8-11 dB under
  the rattle. Measure each candidate's difference from its base (round 3: -4 to +2 dB) before calling tiers different.
- **A take laid to bloom just after its beat must not move the beat**: a mixer that pads a take for a layer starting
  before it pushed the pop 0.3 s late. `make_round1.py`'s `stack` keeps the top layer at 0 and cuts the early layer's
  head.

### The meteor shower (`Review/Meteor/`, 14 cues shipped)

- **Leave every `Retro/` folder out of a round's survey before choosing.** Round 1 drew its designed layers from Pixel
  Combat and a tick from a sampled retro instrument and was sent back whole: "the overall sounds have a retro look".
- **"More impact, like X" rebuilds from X's family and recipe, and louder**: the landing took the totem's meteorite
  slam (other takes) and the statue's recipe (a blast, chunks raining, midrange to about a fifth of the hit's first
  150 ms, a dark space), 2 dB over round 1.
- **A cue among many is judged alone when asked**: the blows on a crystal (its hit, its step, too far) were heard in a
  film of only the player shooting it (`film/solo.luau`), every earlier candidate in it.
- **A juiced take's layers start on its beat**: a layer peak-aligned by `under()` whose own peak comes late (sparkles
  swelling 0.4 s, chunks raining) shifts the whole take before its hit. Lay such a layer from its start (`layer(at=)`)
  and check each take's peak time.
- Not heard in the Lobby.

### The Gem Drill (`Review/Drill/`, 18 cues shipped; its alarm still to pick)

- **A thing of the same make sounds like it**: "check the upgrade pod ones, its 'technology' should be very like the
  one of the upgrade pod". Round 1 gave the drill's machine moments families of their own and the user sent them back;
  round 2 offered, per moment, the pod's own shipped cue (e), it slowed to 0.86 for a bigger machine (f), the pod's
  families' open files (g) and f with g under it (h). Every h won. A new machine in an event starts from the pod's
  shipped cues and their families, played at their pod twin's level.
- **A landing from orbit is a blast, not a set-down**: round 1's landing (a mechanical set-down, a robot's step) was
  "so underwhelming compared to ... the upgrade pod or the cursed totem". The pick lays the totem's landing under the
  pod's, a designed explosion, a hull hit, debris and steam, at -6.
- **Level a twin against its twin**: round 1 had the machine moments 3-4 dB under the pod's own; the pod's cue offered
  beside them would have won on level alone.
- **An event's stream goes on Crowd by name** (`SoundsCore`'s `CROWD_EVENTS`: the drill's bites and chugs).
- **A film that shows a body coming in mid-event finds its faults**: a loop started where the drawn thing is placed
  starts wherever it waits unseen (500 studs under the floor).

### The mission's giant drill (`Review/MegaDrill/`, 11 cues shipped in one round)

- **Read what a shipped cue is made of before laying another over it**: `DrillLand` has the totem's landing in it, and the giant's landing
  played `TotemLand` beside it, one recording twice at once.
- **Measure where a shipped cue's blow falls before building on it**: `DrillLand`'s is 0.21 to 0.24 s into its file, so a landing is heard that
  late (0.3 s slowed to 0.8).
- **The fullest version won seven of the nine moments picked outright**; the fuel's stream kept today's cue, the alarm took one huge siren over
  layers. The breakdown's three small blasts were the only recordings barred: its long fireball, dying motor and tearing steel stayed.
- **What changes over a state is the game's, never baked**: the fires and the welding ship as loops at one level, `megaDrillShow`'s
  `stepDownLoops` turns them down a fire at a time and climbs the welding with the repair.
- **A burst wanted no tune**: its fullest version was taken without the hero's chord over it, where the restart kept its own.
- **A wind-up is cut to the server's time, not the film's**: the film's frames made 1.5 s read 1.55, which would have laid its last breath of
  silence under the burst.
- **To make a page for something new, copy this folder**, newer than the mummies': a take is a list of cues at times (streams, climbs and loops
  alike), every cue keeps its layers apart (`kit.Cue`), `ticks.py` finds a late click in the layer that holds it.

### The Crusher (`Review/Crusher/`, 18 cues shipped in three rounds)

- **An event machine is the pod's make in every moment**, its small ticks and its miss included: those two, built from
  other families, were the only ones sent back. Find each moment's pod twin first (`PodCharge` for a gauge).
- **A progress cue climbs a whole tone a step on one take** (12%, the pod's): 6% over a rolled bag was "not advancing" ("Pitch runs").
- **No cue for what the game already voices**: a crush is an overkill, so the kills' own overkill and mass-kill sounds
  play; the crush and pancake cues were dropped. Lay those shared sounds in the review's bed.

- **A refusal pattern matches the file's name, not its folders**: "splat" refused all of zapsplat and the folder
  `Cartoon Splat and Squelch`.
- **A loop left where its thing was dies with it**: the hum stays where the press hovered, so it stopped dead 240 studs
  under the lifting press; it fades over the lift-off now (`crusherShow`'s `humFade`).

### The Boulder Run (`Review/BoulderRun/`, round 1 out)

- **A thing that travels is heard from a camera that travels with it**: the film prints its camera (CAM) and the
  boulder's middle (POS), and `film_mix.py` pans each cue from that frame's camera and carries the roll's loop on the
  boulder.
- **A cue that leads into a beat the server times is cut to end on it, and started late for a player who comes in**
  (`boulderRunShow.Crack` sets `TimePosition` to `TimeLength` less the seconds left).
- **The stone elemental is spent** (the Gargoyle, the Lich, the T-Rex, the Cursed Totem): a rock creature now speaks
  with Fusehive's fire or lava elemental.

### The Boulder Run's mark (`Review/BoulderMark/`, 15 takes shipped)

- **Sources are taken for how they sound** (the user, 2026-12-12: "Just use the sounds from the assets folder of the
  hdd disk. If you need to use the same ones as other things so it sounds good then go on"): no library-wide check
  before a round. An hour spent listing every file the event rounds decode and classifying 33k files against them
  was stopped. Prefer an unused family when it is as good; name the shared ones in the README.
- **A cue cut to end on a beat rings past it**: the flight's whoosh is started `TimeLength - (flight + FLY_TAIL)` in,
  so its loudest lands on the landing and its 0.15 s tail falls under the slam.
- **Measure a quiet pulse against the event it plays in**: the beat at -19 sat a median 2.8 dB under the gun and the
  roll at its beats (the film's own bed); -16 for the round.
- **The ear names a bag's odd take; a measure only finds the nearest replacement**: asked to fix the beat's b take 3
  and a take 4, a spectrum and decay distance agreed on b's but ranked a's take 2 furthest. Replace the take the user
  names, with the nearest material the measure finds. Four of five moments shipped as d.

### The Boulder Run's slam and stun (`Review/BoulderSlam/`, 10 takes shipped: every round 2 h)

- **A new cue the game already calls falls back to its stand-in until it is in the bank** (`boulderRunShow`'s `play`
  returns whether the cue is there): wiring the slam's own name first would have left the slam silent until its
  upload, the silent-hook trap of the event calls.
- **A loop that lasts as long as a state** (the stun, 1.8 to 3.2 s) is a seamless 4 s loop started with the state's
  word and faded over 0.25 s at its end, never a one-shot cut short.
- **"Not impactful" for a creature's moments means cinematic weight**: round 1's sparkle, simmer, tyre skid and short
  whoosh were sent back; round 2's booms, risers, braams and the thing's own shipped cues (its roll slowed for the
  stun, its roar built for the wake, its rise in the launch), 2 dB louder, were taken whole. A slam asked "like" the
  event machines' blows took their shipped cues with the creature's stone and cry under them.
- **A wind-up the server times is shaped to peak on its beat whatever its source does** (`rev_shape`: swelling from 24
  dB under to its top at 0.75 s, falling 30 dB over 0.35 s), and kept out of the end-of-take fade, which would fade its
  peak away.

### The Crystal Siege (`Review/Siege/`, 21 cues shipped)

- **Every event machine is one make**: "The tech on the siege is the same one as the upgrades pod, crusher, hot
  potato, gem driller, etc. so the sounds should and can be the similar." Its machine moments' a was the pod's or the
  drill's shipped cue, b it slowed, c new, d b with c under: d won every one. Offer the make's shipped cues in every
  machine round, the Hot Potato's and the Crusher's with the pod's and the drill's.
- **A crystal's hurt is the crystal breaking**, a little more each pulse: an energy loop's swell and a mecha thump read
  "cartoonish, like bubbles, not really like crystals", and a warning beep or an electric fault (even the make's own
  beep) "shouldn't be like a crystal being broken? Why it is like beeps?". The thing's own material first, even for a
  warning.
- **A layer refused in its own row is refused in every merge holding it** ("a is bad ... I don't like a on them"): the
  next round replaces it in the merges too.
- **A turret's shots are a gun's**: its held trigger at -17.5, the mounted one's on Focus, every other turret's on Crowd as
  an ally's (`WeaponController.ShowShot`'s `isAlly`). Four guns through the scene pool on Focus would stand level with
  the player's own and duck the crowd for the whole siege.
- A gun that is no player's is fetched with what plays it (the siege's turrets: `warmAssets`' `EVENTS.Siege`): no
  loadout warms it.
- **"Ends in a snap" is a late transient in a layer, found layer by layer**: a fade only turns down what a cut keeps.
  The mount's bolt held its forward slam after the pull and its power-up a tick 0.3 s past its peak; both left at
  -20 to -40 dB were heard as a snap in every merge holding them. Before a round goes out, list each take's rises past
  its body (`Review/Siege/make_round4.py`'s check: 6 dB within 6 ms, above -50 dB) and cut a recording before its next
  event, never after.

### Each event's start call (`Review/EventStart/`, 5 calls shipped: every d)

- **An event's start is called flat, to everybody** (the user, 2026-12-11: "the 'anyone near enough' is not good, it
  should be all, like in the ui sounds, not in the world"): one call per event, `PlayFlatNamed` on Effects (Focus, so it
  ducks the crowd), with its banner or panel, at the meteor shower's -13. The event's own sounds in the world stay where
  they happen; the call is what tells a player across the map that something started. A new event gets its call in its
  first round.
- **A hook with nothing in the bank is a silent event**: the Gold and Gem Zombies' `Arrive` was wired and never picked,
  and the user read it as "no sound or too low". List the hooks still empty when a round ships.
- **A call is judged over a fight**, not over silence: the round's cuts lay the player's AK, hits and kills under each
  call, the crowd ducked as `DUCK` does.

### The Hot Potato (`Review/Potato/`, 11 cues shipped in three rounds)

- **The juiced version won again** (six of eleven outright; the other five sent back for one layer or one fault).
- **The event machines may share sources** (the user, 2026-12-12: the pod, the drill and the Crusher "are the same
  technology so its common that it uses the same sounds", and the bomb is one of them): section 8's "never borrow a
  shipped source" does not hold between them. Say which cue a shared source comes from.
- **A small cue's candidates can sound cheap**: the puff's recorded foley (a vape, a balloon, an air duster) was "bad
  quality" twice. A small cue starts from designed sources like any other.
- **No slide whistles, even for a party bomb**: the falling-bomb whistle and a rising whistle were "cartoonish" (the
  fall's a, the warning's c). Section 2's no-comedy rule holds for an event's toy.
- **A bomb is solid**: a hollow can or cup landing on a head "is like if the bomb is hollow and it's not". A solid thing
  lands short, dense and dark, its ring cut off.
- **A blast cut short reads as low quality**: round 1's were cut to 1.3-2.4 s and were "not impactful". A payoff keeps
  its sources' whole tails, layers a crack, a body and a deep tail, and plays louder (the meteor's rule).
- **A take faded fast where it is cut ends in a snap** ("it cuts so soon"): let every take die away on its own.

### The wave's clear (`Review/WaveDone/`, z shipped in four rounds)

- **"Completed" is pitch, not noise**: an energy blast with a magic climb over it was "a smoke bomb with some little
  sounds", however its brightness climbed. A chord has to land and resolve.
- **Serious, not cute**: a plucked collect chord, a party popper and a crowd cheer were "too cartoonish - childish".
  The pick: a heroic chord blooming out of a heavy metal impact (Skyward Hero, a pack no round had opened).
- **A sent-back moment comes back wide**: "If you only give me two sounds and two remixes we will be here all day, give
  me actual options." Rounds 3 and 4 had 27 families, each its own chord on its own impact; z came from them.
- **A shipped cue's clicks come out by its own round's code**: `Review/Vignette/make_round2.py` rebuilds the old cue
  bit for bit, so dropping its button and switch layers was exact (round 4's Z1 to Z4).
- **It greets a clear field only**: `Rounds.Cleared`'s `isAllKilled` (no round left open), never a wave cleared under
  a skipped one still pouring in, never the boss's way filling.

### The drop pods (`Review/DropPod/`, 9 cues shipped in three rounds)

- **A thing of the pod's make fills its blanks from the machines' shipped cues**: every round 1 d (a machine's shipped
  cue with the pod families' new layers) was picked where the moment had a machine twin (brake, legs, visor,
  power-on, hum, charge-up). Name the new cues for their own thing (`DropPod*`): the upgrade pod already owns
  `PodPowerOn` and `PodHum`.
- **A moment with no machine twin starts from its real object**: a lever built from the pod's unlatch and a grip bolt
  "doesn't sound like a lever"; round 2 offered eight real levers and the pick was a wench lever with a hand brake's
  ratchet, a bolt and the pod's own slam and unlatch under it.
- **Check every bag before a round goes out** (`Review/DropPod/alike_check.py`): rounds 1-2 rolled a file per take and
  the user heard it at once ("take1 is something going up, not settling"); "Bag takes are one sound" above.
- **A small metal rattle under a roar reads as "two cans hitting each other"**: keep a cabin's shake in its roar.
- **A cue riding the camera's own vehicle is played on it** (`PlayNamedOnPart` on the pod's heart): the shipped fall
  stays where it was played and fades as the view falls away.
- **The audio quota is the key owner's**: 2,000 a month for an ID-verified account, 100 for one that is not
  (2026-12-14: the group key's owner hit 100; verifying lifted it the same day).

### The Toad Ride (`Review/ToadRide/`, 18 files shipped, picked in round 2)

- **Round 1 was three sets on a film and came back: "make a page for the sounds just like Sounds.md says".** Even a first
  guess at a move's sounds goes out on the page, its moments apart, its sources through the check.
- `make_round2.py` is the page for **one thing on one film with no kit to load** (its cues off the film's `.cues`, its
  layers as `p(file, lane, speed, seconds, dB under)`): copy it for the next movement. `test_page7.mjs` drives it.

### The Mine Cart (`Review/MineCart/`, 20 moments, 68 files shipped, C for all in round 1)

- **What rolls is one long loop with no beat in it, its knocks a cue of their own, one an axle**: the clack-clack then keeps time with
  the wheels that are seen, at any speed. The loop is told how loud and how fast by steps (`animalBox.OnRoll`), never each frame.
- **A loop that follows a motion ends wherever that motion stops being stepped**, not only at the motion's own "off": out of sight, put
  away (down, a pod's seat), a paused match, another ride, out of hearing. And it is told again every half second while it goes, or it
  stays silent for whoever comes back into hearing at a steady speed. Each of those is played headless with the voices' `IsPlaying` read.
- **A loop is banked as a bag of one** (`Roll/Roll1`): `SoundsCore.FindTakes` finds no takes for a clip that is no folder, and says nothing.
- **A thing put on says nothing until it has stood on the floor half a second** (`Tune.SETTLED`): or a player who joins falling hears it land.
- **A ride's sounds are played on a wall, a stair and a quick strafe before they are done** (found in Studio, 2026-12-31; the films only ever rode an open field). A body pushed at a wall stops and starts four to ten times a second, and each said
  its set off and its brake; a stair's step was a whole landing, the heaviest cue there is. So: a count of late stops and starts that hushes both (`FLUTTER`), no tip under 8 studs a second, and under 0.2 s off the floor is a `Bump`. A new ride
  needs the same three.

### The Stone Colossus's throw (`Review/ColossusThrow/`, round 1 out)

- **A new attack of a creature already voiced is built on its round's kit**: `make_round1.py` loads the Mummies' round 6
  (`p`, `hit`, `move`, `cry`, `take`) and adds its pools to it; its page is theirs on the move's own film, which prints a
  `[cue]` line where the game would play each sound (`Assets/effects/mummy/throw_film.luau`), so the round's times are the
  film's and never typed.
- **Its voice is the series of its creature no cue ships yet** (the stone life form's winning roar), on the frames the
  clip heaves; its body is its own body's series, shared with its other blows on purpose.
- **A take written for a review is 24-bit, brought under full scale**: a take levelled by its body peaks over it, the
  late-swell check reads no float WAV, and the ship sets its level by Volume anyway; the page plays it at its level.

### The disco (`Review/Disco/`, 17 files shipped in two rounds)

- **The library has no dance music**: the three grooves (Disco, Funk, Party) are synthesized (`music.py`, on the Boombox's `synth.py`) at the event's 120
  a minute, 16 s loops whose bars start on the drop. A server rolls one a run; `Disco/Music` puts the track back on the beat when it drifts
  over 0.05 s (read in play: within 0.016).
- **"Add the variants X and Y" beside a pick is a bag**: the pick and both play in turn.
- **A barred recording bars every version that holds it** (the reel in a and d): the moment goes back out with other kinds.
- **Measure when a swell peaks, not its length**: whooshes cut to the second had peaked at 0.2 to 0.4 s and were over before the landing;
  `lead` lines up the energy's height. A quiet start trimmed at a tenth of the peak pulls a swell early the same way.
- The event's landing is its first opening: one sound for both. Its fall plays the moment the event is heard of, so the lobby fetches it
  ahead (`warmAssets`), and one that still comes late starts as far in as the fall is, to end on the landing.

### Meteors seen from space (`Review/SpaceMeteors/`, 20 files shipped in three rounds)

The tutorial's drop and the mission map's planet, one family for both (`Sounds.Space`, played by
`GlobalClient/Utils/spaceSounds`; its README has the recipe, the sources and the wiring).

- **Space is heard as it is felt**: muffled (the top off at 1.3 to 2.6 kHz), a low drop under each blow (62 falling to 31 Hz,
  driven into its overtones for a phone), the body's 150 Hz - 2 kHz brought up, and a dark echo after a breath (0.11 s
  pre-delay, 2.2 s, under 650 Hz). A far blow's boom comes 0.06 s after its flash.
- **Every distant boom in the library is 85 to 100% under 150 Hz**: as it comes, a phone plays none of it.
- **A bed is a noise drone, never a tonal pad**: Surreal Drones' "Tonal" ones scored 0.65 to 0.75 on `musical.py`.
- **A rain of a hundred landings is one sound**: thinned to the biggest every 0.11 s and levelled as a whole.
- **A step of a ladder is its own sound**: one difficulty sound played for HARD, NIGHTMARE and HELL alike was "strange";
  NORMAL has its own too, played going down as much as up.
- **Fetch a scene's audio as it opens, not as its moment comes**: fetched as the fall began, no landing had loaded.
- **"Too low quality" was the processing, not the sources**: steep low-passes on every layer, a sub driven into distortion,
  a mono echo under 650 Hz, linear-interpolation slowing, and a page in mono at 72 kbps. Distance is a gentle top roll-off
  and a wide stereo echo; slow band-limited; review in stereo. Round 3's "better space" (c) was picked for every moment.
- **ffmpeg's default AAC coder can loop for ever on a mix** (to a file, never to null): `-aac_coder fast`, and a film's
  pictures and its mix encoded apart, then joined with `-c copy`.

### The mummies (`Review/Mummies/`, eight rounds, all shipped; `preview/Mummies_final.mp4`)

- **A cue for a climb out of the floor ends as the body is out of it, not as its clip ends** ("goes for a lot more than
  the actual going out of the ground"): the Spawn clip's last part is the body settling into its Idle. Measure it off
  the mesh (`out_of_sand.py`: the share of its points under the floor, frame by frame); the clip's own `out` runs up to
  0.35 s late.
- **A climb is one sound a body** (`Sounds.Horde.Rise.<set>`, 3 takes a type, the Mummy 4): its landings and its voice
  are in the take, so it is one voice where it was four or five, always whole, and as it was reviewed.
  `Client/Utils/riseCues` (`lune run tools/lune/risecues.luau "$PWD"`) plays it from a body's arrival, drawn or not: 3
  at once on High, 2 on Medium, 1 on Low, one more for a close one; a held match holds it. **A changed Spawn clip needs
  its takes made again** (`make_round5.py`'s `score` and `VOICES`, then `ship_picks.py copy`, upload, `ship_picks.py
  lines`).
- **A cue picked close up is checked at the distance the game plays it**: waves climb out 60-85 studs off, where the
  rise at Min 16 came 12-15 dB down, under the player's steps. It ships at Min 32, filmed on a wave (`wave_film.py`).
- **A horde's feet are a bed, never a cue a body** (334 steps a second with 150 walking): two loops on one emitter,
  their level by how many walk near, and the nearest three bodies' own steps (none on Low), each as its foot lands
  (`Client/Utils/hordeFeet`, `Sounds.Horde`; `lune run tools/lune/hordefeet.luau "$PWD"` after changing it).
- **The horde's feet stay under the player's own** (the user's, 2026-12-15). A step of the player's is -19 at its Volume
  but -28 at the 12.5-stud camera (its Min is 5), where the picked film's horde was -21: level against a cue as it is
  heard there, not by its line. The horde ships 3.4 dB under at its loudest (`make_final.py` stops under 3) and fades
  with the zoom as the player's steps do. To make the horde louder, raise the player's steps first.
- **Fired clay**: the library has one ceramic statue and some plates; a dry brick knock or scrape rung through a pot's
  tones (`make_round4.fired`) makes the rest, one clay for every knock.
- **ffmpeg's AAC encoder hung forever on a mono track at `-b:a 192k`**: a review's video takes a stereo track and no
  bitrate.
- **A round is built in memory, not a process a filter**: hp, lp, speed and the body level run through ffmpeg had not
  finished a round in ten minutes; the same in numpy (`make_round4.hp`, `lp`, `speed`, `body_db`, equal to ffmpeg's)
  took a minute.
- **A type's voices are its own bank** (`Sounds.Enemies.<Type>`: `Idle`, `Attack`, `Death` and its own moves;
  `ship_voices.py`). **An attack whose wind-up differs names its own** (`TEnemyAttack.Sound`: the Embalmer's `Wrap`, the
  Guard's `Charge`). It is the body's one sound (`Client/Utils/bodyCues`, `Tomb.Say`): the next takes its place (charge,
  run, skid), the Roblox menu holds it, and it dies with the body, so a statue shot in its fuse goes quiet. Swings and
  leaps are thinned to one every 0.25 s; a bigger blow is always heard. The Colossus's steps and the Pterodactyl's wings are
  their own, apart from the horde's feet (`hordeFeet`, `TOwn`). **A blow's own landing is `TEnemyAttack.BlowSound`**, a
  bag under `Enemies/Attacks` (the Focus bus), in place of its shape's: without it every warned blow lands with the
  crowd's `Slam`, so a landing made for one type is heard on top of it.

### The trader robot's stall and the Mythic Chest (`Review/Stall/`, 33 moments shipped in five rounds)

- **Read as cartoonish or retro** (round 2, 2026-12-18): Gamemaster's small sci-fi shield devices and electric sparks,
  glitchedtones' teleports, "device on" and machine charge, ESM's cork pops and potion bottles, zapsplat's
  `multimedia_game_sound_coins_*` collects and drops. A thruster "of fire / plasma" is a designed thruster or jet (Surreal
  Drones, 344 Audio's Air Designed), never a sci-fi engine hum.
- **A body's small moves are one track shaped by its measured speed** ("every sound should be shaped around the movement
  to make it look like its coming out of its arms"): `Stall/make_round3.build_shaped`, the T-Rex's `shaped` on a rig's
  hand speed against its root, gated over the sways.
- **A creature-wing pack may hold two flaps in one file**: count the envelope's peaks before using a file as one stroke.
- **A machine's arm is voiced by its joints, not its hand** ("you're using it for more movements that I see, like
  probably the fingers"): a servo per move of the shoulder or elbow turning against its parent (over 60 degrees a second,
  reaching 200, 0.15 s or longer), its volume, pitch and brightness that joint's speed, dying away after; both arms at once
  one sound (`Stall/make_round5.build_arms`, as games drive a servo loop from the animation's joint speed). A hand's travel
  counts every wrist turn and sway.
- **A rigged prop's sounds ride its clips' own clock**: `StallController/Cues` plays a generated table (`CueTimes`, by
  `Review/Stall/ship.py luau`) beside `Rig.Passed`, each cue started its lead before its event; a body's servo is a
  baked track a clip, faded when the clip is cut. Re-run `ship.py luau` after a clip's events change.
- **A sound played many times in a row needs as many distinct takes as it has plays in view** ("it sounds too much per
  entrance"): eight, every take sharing no recording with the one before (`make_round5.combos`).
- **A level picked with a moment heard alone is checked against what plays under it in the game** (the user, after
  playing it: "the sounds of movement of the robot don't really play"): the arm servo at the review's -21 sat level
  with GOOBER's hum, or under it, in every band from 250 Hz to 8 kHz at its loudest tenth (the hum plays the whole rest).
  It goes 9 dB over the review (`ship.py`'s `ARMS_OVER_HUM`, in its lines' Volume, so no new upload). Measure a cue's
  loudest moments by band against the loop under it before calling a level done.
- **A machine's sound is played by the machine's own beat, for everybody** ("the shredder doesn't have sounds?"): the
  shredder's bite rode GOOBER's flinch (the Sad clip), which is a reaction let go while GOOBER is busy and is played for
  the seller alone. It is `Cues.Play("Shredder", hopper)` as the relic lands, `CueTimes.Leads` starting it at its bite.

- **Round 1 was "not how you do sfx"**: built by the Mummies kit from raw recordings (a car window's motor for servos,
  plastic grinding, door creaks), every layer band-passed 90 Hz - 9 kHz, resampled and cut to 0.15-0.6 s. A new thing's
  versions are whole voices from designed packs, each recording played whole and unfiltered with its own tail
  (`Stall/make_round2.bake`: onset or peak on the beat, `keep` only where the next move covers it, `lead` to start a long
  build at its plateau). The Mummies kit is for a horde's recorded voices, not a new thing's design.

- **A new thing's round can go on the Shared round's page** (`Review/Shared/page.html`, fed by `Stall/build.py`): it
  has everything the user asks of a page (a version alone or on its film, Pick, a comment, find others, two mixed, every
  film whole). Each film is a "screen", each moment a "sound" whose plays carry their film, time, dB and speed.
- **A bag is the takes nearest each other of twice as many drawn** (`make_round1.score_takes`, `DropPod/alike_check.py`'s
  distance): drawn at random from a varied series, ten bags came out over 10 apart where the shipped chest knock is 7.1.
- **A series named as one may hold two kinds**: Gamemaster's code-fail tones run from 86 to 10,300 Hz; a pool keeps the
  ones that belong together (`pools.ONLY`).
- **A giant robot's servos are the Mecha pack's**, never a small robot's motor slowed (zapsplat's still centre at 1.4 to
  2.1 kHz at 0.55) nor a car window's motor (recorded foley, sent back with the rest of round 1).

### The stall's vases opening (`Review/VaseOpen/`, 18 files shipped in one round)

- **Three whole soundtracks for a film are not a round**: sent back at once ("you should've read the sounds md file"). A moment at a time, and every version
  sent before stays on the page: four of the nine picks were from the sent-back films.
- **"It cuts too fast" was a trim**: the file ended 11 dB under its peak. A pick's file is measured at its last 0.1 s (-40 dB or under) before it is offered.
- Played by `StallController/Cues.Vase` on `vaseOpen.OnBeat`; the slot's is flat (`PlayFlatNamed`), as the hotbar has no place in the world. A fresh good is GOOBER's own
  snap, already in his clip. `ship_picks.py` writes the files and the bank's lines.

### The tutorial (`Review/Tutorial/`, 75 files shipped in four rounds)

`Sounds.Station.Dig`, `Deck`, `Intro`, `Field`, `Cannon`, `Space`, `Photo`: every one plays flat.

- **A run of moves on fixed beats is one baked file** (the rifle's fall, the photo's day, the shard's flight and catch, the
  Cannon's charge): a beat moved there asks for a new bake (`tutorial_round1.py`).
- **Gamemaster's electric pulse hums, power-ups and device flashes, its rune and glitchedtones read "too retro /
  cartoonish"** at the head of a cue; under a juiced one they were taken.
- **A thing that falls from far starts from nothing**: cut to its picture, a swell that began at full was "in a snap".
- **A row of small hits is "too much punches, like a rattle"**; glass in a crash reads as crystal.
- The Cannon's scene lands the beam itself, so the cast's own shot is held then (`AbilityController/Cues.Hushed`).
- **A thing that is seen to hit once has one hit**: two small taps after the headset's crash were heard as wrong.
- `Cannon/HeldBreath` and `Field/BravoFound` hold a CC BY 4.0 heartbeat (freesound 266531, acertingart): keep its credit.
- `film/dig.sh`, `station.sh`, `cannon.sh` record what the scenes' code asks for and when (`times.py`): run them after wiring.

### Bravo's and GOOBER's voices (`Review/BravoVoices/`: 30 shipped in three rounds, the missions' six on 2026-12-20, five said anew and four of the tutorial's added on 2026-12-21)

- **The voices are made of sounds, flowing as the tutorial's first stand-ins did** (`Assets/cinematics/intro/voices.py`):
  syllables run into each other, 10 to 30 ms apart, each on its own pitch glide, pauses only at a phrase's end. Sent
  back: Undertale blips with silence between them ("the little sounds have little pauses in between"), and real voices,
  ElevenLabs' or re-sung ("Only with sounds, not with voices"; ElevenLabs was the comparison only).
- **Picked: set 5, the stand-ins' own synth with what read as a machine fixed** (`round3/flow.py`'s `synth_line`: a
  Rosenberg pulse with jitter and shimmer instead of 25 equal sines, breath on the pulse, vowel bands gliding from one
  syllable into the next, a speaker's tube length), Bravo's seven lines on `voices.py`'s own specs and radio.
- **GOOBER: AE's whole chain** over the same synth (`round3/goober_full.py`): the user's tutorial (MRVPWR's short,
  `EchoVoice/round7/robot.py`: three copies through a tiny reverb, two 10% down, one through a 45-band vocoder with 5%
  noise) with an octave double at -9 dB, then the Ultron stack (`round8/ultron.py`, overdrive 0.35). Unlike AE, all of
  the pitch swing is kept, so GOOBER's moods stay in it ("too boring" flattened).
- **A line finds its voice by its words**: `UI/Radio/Voices.luau` (written by `round3/ship.py luau`) maps each
  line's text, rich-text tags taken out, to its name under `Sounds.Voices.Bravo` or `.Goober`;
  `UI/Radio/speak` plays it for `DialogueController.Goober` and `Bravo` and for the lobby's line; any new line (a faceless `Say` too)
  replaces it, a skip
  (`End(true)`) stops it, and a scene's `Cut` lets it play out (a cut line's file holds its own static burst). **A line whose words change goes silent** until it is rendered again
  (`ship.py`'s `NOW_SAYS`, then `copy`, upload, `lines`, `luau`); `ship.py check` lists lines the code no longer says.
- Levels: one Volume a speaker (`TARGET_DB` -13 in game, on Focus, so the crowd ducks under it), kept in `ship.py`'s
  `VOLUMES` (worked out again with each line added, it moved every older one), the lines' balance as reviewed. `late_swell.py` flags lines that start a sentence again after a pause: speech, not a fault.

### The Dragon class and its two movements (`Review/Dragon/`, 43 moments, C for 41 of them by the user 2026-12-31; its voice, its breath out and its near flames made in round 2, in the bank, NOT heard by the user yet; its claw went on in a round of its own, the last section here)

`Sounds.Abilities.<FireBreath*, FireTornado*, FireFloorLoop, WildfireLeap, DragonForm*, Dragon*, DragonWings*>`, `Sounds.Cosmetics.DragonRide.<Step, Jump, Stroke, Land, Lick>` and `DragonFlight.<Stroke, Surge, Glide, Land, Brake>`. What is seen at each is `Assets/sounds/Abilities/SlimeDragon/cues_*.md`.

- **Hits with nothing under them read as a sound that stops** (2027-01-01; sent back twice as "the sound stops or there is a silence moment"): `DragonFormChange` fell 20 dB between its hits three times. Lay the cue on the move and print each 50 ms before looking for a cut in the code. Now a fire
  burns under it from the press to the flame (`Review/Dragon/make_gap.py`, D, passed by the user).
- **The dragon roars WITH its flame and never on its own** (the user, on round 1's page: "There shouldn't be a roar or something?", "a dragon breath going out, after a roar"). Their older "never roars" was about the change stopping to roar: read what a no was said about before it is made a rule for the whole creature. The change stays without a voice.
- **One voice, three sizes** (`make_round2.py`, `SIZE`): the same lions, alligator, grizzly and dinosaurs 9, 7 and 5.5 half steps down, 2.3, 1.45 and 1.25 s. Slowed that far it held -27 dB over 4 kHz: breath through teeth and a real flame that opens and closes with the voice bring it to -15, never a filter.
- **A long voice rides the mouth**: a start cue of 1 s could stand where it was played, one of 2.5 s cannot. It is kept (`form.Roar`) and fades with the flame.
- **"Sounds like a vacuum" is a level that stands still**: over 700 Hz the sent-back near flames moved 1.2 to 1.4 dB from one 25 ms to the next, the new ones 3.6 to 5 (`checks2.py`). `grains`' evening made them so. Leave close fire as recorded, tear single tongues off over it, hold only its half seconds to one level, and look for a line that hums (`steady`).
- **A flame that is thrown is not a fire that burns**: the library has fires and explosions, nothing from a nozzle. The jets are flamethrowers, a balloon's burner and roofers' torches (Freesound, CC0, `_sources/README.md`), deep fire under them.
- **A loop heard near and far is two loops**, `<name>` and `<name>Near` (the hiss, `LinearSquare`, gone at 80 studs): `Cues.Loop` plays the brother by itself when the bank has one. Never a filter.
- **A road of fire is one bed** at the burning floor nearest the player (`FireFloorLoop`), as loud as how much burns there; never one a patch.
- **A flame starts when it is seen to leave the mouth**, 0.1 s after the press, not at the press: its loop began under the breath drawn in.
- **A heavy foot is 0.3 s long, not 0.06**: the big footsteps of the packs are cut short, and one on its own is a tap. Earth, a thud and what it breaks loose after it are what makes it weigh. `checks.py` prints how long each is heard to -20 and -30 dB: hold it beside the family's.
- **What a player wears all match is told apart from what they cast**: the worn wings at -25 to -28 and only when they do something big, the ridden dragon's paws at -27, the casts at -15 and up.

### Sources

The library is `/mnt/HDD/Assets/Sounds`, each pack's archive beside its unpacked folder (older packs' in `Zips/`).
Packs the user buys land in `~/Downloads/sounds`. Each review's README names the files its picks use. What the library
holds for a need, and what it lacks:

- **Voices with many takes of one creature** (a groan, a wind-up and a death in one voice): Gamemaster's `troll_monster_*`
  (breath 6, growl 18, growl_long 12, attack_fast 11, hurt_pain_short 23, death_slow 9, ...) and `zombie_voice_*`; Fusehive's
  `<Small|Medium|Large> <MAMMAL|LIZARD|BIRD|FISH> or REPTILE Voice` (idle, warning, attack, hurt, dead: 4-11 each; no DEAD
  for the small bird). `zapsplat_horror_ghostly_breath_male_dry_low_pitched` (11, dry). zapsplat's `horror_monster_deep_*`
  and `demon_monster_*` are one take a name: no series, so no variant.
- **Creatures**: `Dinosaurs/` (KingBell, Ririsaurus, Smartsound's colossus steps, Fusehive's Creatures, Monsters,
  Beasts, Dragons & Dinosaurs: every creature in every mood, plus falls, thumps, throws, bites, breaths). The only real
  T-Rex is 344 Audio's (`Sonniss/`). `Insects/` (Leohpaz's Insectoid Creatures, zapsplat bugs), `Monsters/` (zapsplat
  monsters, growls, slime, and a gore folder that is never for this game: ContentRating.md; `Monster Fight`; `Ghost Breath`; Ririsaurus' Abyssal Horror "Deep One", commercial use,
  no redistribution). No spider, silk, shark or bite in water.
- **Weapons**: `JSE - Melee Weapons` (several takes a file), Forge & Fantasy (`IMPACTS/Powerful`, `Axe`, `Bow`,
  `Crossbow`, `Whip`, `Whip Chain`, `Slingshot`), `Epic Stock Media/Game Weapons Gun & Firearm` and `/Fantasy Game`,
  `Guns/OGsoundFX - Hand Guns SFX Pack` (designed: flare gun shots, hand guns, impacts, whips, shell drops, loading).
  Minigun: only Gamemaster's `gun_auto_barrel_spin_*`, no minigun shots. No rocket in flight, harpoon, spear gun or
  burning flare (Freesound's "Road Flares", Airborne Sound's Fireworks were offered).
- **Objects**: `Toy Blocks/` (Stormwave's Lego), `Bricks/`, `Rocks/`, `Toys/` (Skyclad's chattering teeth), `Vacuum/`,
  `Guitar/` (acoustic foley, Dark Harmonics' distorted effects), `Fishing/`, `Cable/`, `Tape Measure/`, `Water/`
  (zapsplat: whooshes, splashes, drags, a waterfall's long steady rushes that loop, underwater), `Kenney/Casino Audio/`
  (CC0 dice and chips), `Frogs/` (OpenGameArt CC0 croaks, quiet: peaks near -40 dBFS), `Witch/344 SFX - Witch
  Essentials` (cackles, broom fly-bys with a laugh in them, cauldron, spoken spells).
- **Kenney** (kenney.nl, CC0) is the first place to look for a real object the library lacks: its download is GET
  `kenney.nl/download-link/<the page's data-download-id>` with the page's cookies and Referer, which returns the zip's
  `url`.
- **Loops**: Gamemaster's sustained sci-fi and glitchedtones' Force Field, Drone and Hover fade in and out: not loops.
  Seamless as authored: `fire_large_flames_magic_loop_01`, `sci-fi_forcefield_hum_loop` 01, 02, 06, 07, 09,
  `sci-fi_vehicle_spaceship_jet_engine_loop2`, `sci-fi_sub_bass_rumble_loop`, Gamemaster's `wind_general_*_loop`,
  the Death Ray pack's loop.
- **Bright packs come down to read big**: the reel 86-91% over 6.5 kHz, the tapes 86-98% over 2 kHz.
- **Duplicates**: several packs repeat others byte for byte (Monster Insects inside Fusehive Creatures, Monster Fight
  partly in Monster Sounds, a water whooshes zip already in `Whooshes/Water`): compare by checksum.
- BeACastleLord's shard burst ice is Gamemaster `ice_spell_impact_shatter` (01, 02, 03, 05, 06, 08, 10).
- Local Stable Audio is not installed (repo absent, weights gated). ElevenLabs costs credits: ask first.

### The crystal rain (2026-12-23, my picks shipped, NOT heard by the user)

`Review/CrystalRain/` (README.md; page `round1/Crystal_rain_1.html`, three named versions a moment, the third in the game): `Events/RainTear` (out of the roof, -14), `RainSmash` (a plain one on the floor, -9.5), `RainStab` (one that stands, -8.5: nothing breaks
in it). Made of the cave crystals' own sources and tools, so they are one family. `CrystalMined` is never a landing's here: it is the reward for mining one. Another pick: `ship_picks.py Smash=A`, upload, its lines in Sounds.txt, `build.luau`.

### The cave's drills and crystals (2026-12-23, picked by the user: C, everything together, of all twelve)

`Review/CaveCrystals/` (`Events/MapCrystalGrow`, `MapCrystalFall`), `Review/CaveDrills/pods/` (`Events/BoreIn`, `BoreLand`, `BoreOut`, `BoreRide`, both pods) and
`Review/CaveDrills/goober/` (`Stall/Cave*`, `ArmsCave*`; their times `cue_times.luau`, which `Review/Stall/ship.py luau` lays into `CueTimes`). Each has its page with
three named versions a moment; the third is in the game.

- **No small pick on stone at a big blow** ("too acute", the pods' piece 43, a tap at 2,400 to 4,900 Hz as the point meets the floor): a low stone knock (`rock_impact_small_hit_*` at
  0.75, 250 to 650 Hz) took its place in all three `BoreLand` takes, 4 to 10 dB less over 2 kHz in the first 50 ms and the same weight. A tick on the first sample is measured with
  a window that starts at full: a Hann hides it.

- **One drill, three machines**: `pods/voice.py`'s `bed()` driven by the move's own speed (`bore.luau`, GOOBER's `travel.py`): held by the rock it drops and its
  teeth come slower, where the rock gives it runs up. A machine's sound follows its curve, never a loop laid under it.
- **The giant drill and the Gem Drill in the cave** (`Review/CaveDrills/giant/`, six cues of two takes; the page's c shipped before the user's pick): the same voice as a bigger machine
  (`pace` 0.7 and 0.92: lower, slower teeth), the breaks at 0.72 and 0.9 of their speed, a longer room; the slam has its own landing from the other maps in it (`MegaLand`, `DrillLand`).
- **A fall of any length is one take whose END is the smash**, started part way (`MapCrystalFall`, 1.2 s). A library wind that slides down into it is a bomb whistle: look at the spectrogram.
- **What plays past its body's end is heard where it was played** (`Cues`' `FIXED`): GOOBER is gone 1.4 s before `CaveDown` is.

### The giant crystals out of the floor (`Review/RootCrystals/`, 9 files shipped 2026-12-23 as my suggestion, not yet heard by the user)

`Events/RootRumble`, `RootBurst`, `RootPulse`, `RootPulled`, `RootsDie`: Break the Crystals in the cave (VFX.md 125), three named versions each on its page.

- **A warning that ends in a blow is one take whose END is the blow**, as a fall is: heard late it starts part way, and the blow is a cue of its own on the client's own frame.
- **A hole before the blow**: 0.16 s of nothing where the floor draws breath makes the burst bigger than 3 dB more would.
- **What ends everywhere is played flat, once** (`RootsDie`), and what is at the thing (its shatter, its root going down) stays at the thing.

### The Spider Queen's cave family (`Review/Infested/`, 80 moments, 222 files, picked by the user in two rounds, 2026-12-24)

Nine monsters at once (`Enemies/<Type>`, nine blows under `Enemies/Attacks`, `Horde/Rise`), three versions a moment on `round1/Cave_family_1.html`; README.md has when each is called.
Round 1 gave everybody the same feet and clicks and was sent back for it; round 2 (`cave_round2.py`) gives each a foot, click, stone and crack of its own under the same picks, and all 62 were
taken. **A family is told by its voice, never by one shared click.** The miner's picked voice: a man short of breath, with the spider quieter inside him.

- **Every layer is tagged as it is scored** (`cave_kit.py`: V the voice, M the body and what it hits, B both), so "the creature", "its body" and "both" of every moment come out of one score.
- **A move's sound starts with its clip and never holds its landing**: the landing is the warning's own (`TEnemyAttack.BlowSound`), so neither is heard twice and a blow late on one client is still on its light.
- **An enemy's move that asks for an answer plays on Focus** (`SoundsCore`'s `FOCUS_ENEMY_CUES`), the rest of its bank on Crowd: on Crowd a held trigger ducks it and a phone's few voices drop it.
  Measure the part BEFORE the blow against the gun's bed (-17.5), not the whole take: the spit's gags and the beam's charge were 6 dB under their own takes.
- **A charge climbs all the way**: every layer of it on one drawn curve, then 0.05 s of nothing before the shot. A designed wind-up has bumps of its own: read its envelope at 40 ms.
- **A pulse follows its light, not its clip** (the mine's: brightest 0.33 s after each beat): read the effect's code before the loop is made.
- **`kit.write` writes a take peaking at -1 dB, its level is only in the listing**: a film mixed off the files alone plays every cue at the wrong level.

### The Cave Scorpion (`Review/CaveScorpion/`, 8 moments, C for every one in one round, 30 files shipped 2026-12-25)

What was the Skull Crawler (its bank paths keep that name: `Enemies/SkullCrawler`, `Enemies/Attacks/CrawlerLand`, `Horde/Rise/SkullCrawler`). Three ideas, each carried through every move: its shell, its steel, and the one
picked, **The rasp**: an insect's hiss with a little shell and steel under it. The Nest Walker's `Hatch` ends on the same voice, a newborn's (`hatch.py`: the shipped score at its shipped gain, only the cry changed).

- **An insect's hiss is pulses, never one breath**: a puff of air (a spray bottle, an octave down) over a zip's teeth, 0.04 to 0.18 s each. The pulses quicken before a move, so they tell it, and slow down and sink in a death. One long hiss reads as a snake.
- **Bake a blow at the game's pace, not the clip's**: a clip is stretched to its attack's `Delay` (`ClipImpact` over `Delay`: this sting is at 0.59 s of the clip and 0.44 of the sound).
- **A quick walk sets a step's length**: `Tune.CLIP_PACE_MOST` and the clip say how often a foot lands (0.087 s here), and a take is shorter than that. More takes, too: six.
- **A click levelled by its body alone is far too tall**: each cue's tallest sample was held within 2 dB of what the shipped cue it replaces peaks at (`TALLEST`).
- **A hit is laid by its blow, not its first sample**: a stab's recording takes up to 0.05 s to get there.
- **Its leap's warning is on Focus** (`FOCUS_ENEMY_CUES`, `Pounce`; the user, 2026-12-25), so gunfire never covers it; the rest of its bank stays on Crowd.

### The T-Rex's six scenes (`Review/TRexStory/`, 38 moments, 43 files, C for every one in two rounds of one answer each, 2026-12-24)

Whole scenes scored at once, on their finished films. Every pick was "everything together".

- **A scene plays flat, so its cues are STEREO** (`story_kit.py`: `pan`, a space with two different sides, a stereo page): the mono kits are for what stands in the world.
- **Versions are the score's tags** (B in all, S body and floor, G crystal and light, V voice): A and B are two readings of the moment, C all of it, so one score makes the three and C is never a pile of finished cues.
- **A wind-up is one file whose END is its blow, with 0.1 to 0.2 s of nothing before it**, the blow a file of its own. The roar and the heart's burst were built on that hush.
- **One creature, two states**: the same animal's recordings, whole and ringing through crystal (`sings`: the voice heard through a crystal's own ring, nothing beside it), or cut off by his jaw in the middle and left with a growl.
- **What the game plays by itself is laid under a scene before it is judged**: the pods' legs were heard while only a tail was seen, and four falls drowned the beat the scene is about. EyeFire brings its own cue.
- **A held note after a blow is a chord**: the light's swell stays under the word and dies there.
- **A cut that starts before its hit is levelled on hiss**: a file of four steps is cut from the frame each lands (`survey` its envelope), or a short piece comes out as loud noise (over 0.7 of it above 2 kHz gave it away).

### The Crystal T-Rex's fight (`Review/TRexFight/`, 40 moments, C for 39 in two rounds, 80 files shipped 2026-12-24)

- **Judge a fight's sounds on the fight's own code**: the page's films run the real `BossController` on ror (`Assets/effects/crystalrex/film.sh`) with a stand-in for the boss's sounds module that prints every moment as it is asked for (`films/cues.luau`), so each
  sound is laid on the second, the gap and the wind-up the game gives it. It found what no film of a clip shows: every footfall already played (six moments had a foot of their own in them), a breath over the wind-ups, one tear for nine crystals, a moment never called.
- **A row the server raises piece by piece is a bag of short takes that run into each other** (0.6 s each, one every 0.2 s), never one long file: the same cue then serves a wall, a star of rays and any tempo.
- **An attack's wind-up is measured against a held gun with its hits and kills** (-13.2 now), not against the blow after it: at -13 it was level with the bed, at -11 it is over it.
- **A bare or wounded giant keeps its weight**: his quick short step with the heart bare was sent back ("He is still massive, it strange if his steps didn't sound as deep as in its normal form"). A state changes what is on him, never how heavy he lands.
- **A scene's cue borrowed by a fight comes far down**: a scene plays flat, so its line has no Min, and at 63 studs it was 16 dB under what the page played. Give it a line of its own in the fight's bank, the same id with the fight's rolloff.
- **What breaks a move is not one of its sounds**: the crack that sent him under was faded with the move it cut. Read a playtest's cues for Volume 0.

### The Queen's six scenes (`Review/QueenStory/`, 70 moments, all picked by the user in two rounds, 2026-12-24)

The T-Rex's method on 117 s at once; `queen_kit.py` has her voice, silk, steel, bone, shell and eggs, `scenes.py` the mix.

- **Read a scene's beats out of its own script**: wrap the `Scene` class's calls (`play`, `spray`, `knock`, `strand`, `pod`) and every blow, thread and knock comes out with its second. A clip file's clock may not be the film's (m2_entrance: 0.45 s ahead).
- **One creature in two bodies** is the same recordings at two speeds with one thing of its own each: the bone one through a hollow box's short ring, the red one with gunge that follows her cry's own loudness.
- **Silk is never a note**: two rubber bands a few semitones apart, slowed, with a rope's creak. One alone sings.
- **A cue a scene is its air** (15 to 22 s): it holds its breath at every hush, and a scene stopped early must fade it (`SoundsCore.PlayFlatNamed` hands the Sound back for that).
- **A crowd's own cues under a scene are counted**: seven monsters climbing out at their own Volume stood 3 dB over the boss; four at 0.45 sit under her.
- **Silk is ropes under load**: plucked bands over half of a cue with steel edges ticking were sent back beside one that was half creaks and 1% steel. Measure the share of each family in what they liked before remaking what they did not.
- **A monster in a scene sounds as it does in a match**: its own bank, Volume, distance and feet, never a groan like it.
- **A boss's scream in a scene is the scream it has**: a new one in the same voice was missed as "the scream of before". One, not three, unless the body throws three.
- **A cry has an end**: held to its break, then sagging 0.35 to 0.5 s under what comes next, ducked there and never cut (cut dead only where a blow does it).
- **One leg is told apart by being heard over the body**: a bed of everything moving hid which leg it was; its own touches 6 dB over it, a little to its side, said so.

### The Red Queen's fight (`Review/RedQueenFight/`, 33 moments, C for 32 and one mix in one round, 69 files shipped 2026-12-24)

- **A bank may come after its hooks**: `redQueenSounds` skips a cue with no line in the bank, so a fight goes live and is playtested before its round is answered. Its builds and gaps are read by the film's stand-in out of the game's own file, so page and game never differ.
- **A wind-up's end is found, not timed**: the wind before her blades ended 0.35 s early on a lane whose floor began further on. The code asks the floor where the blow will be, then starts the cue its own length before.
- **What flies is carried** (`Follow`): a one-shot left where it began slides into one ear at 80 studs a second. A pass-by starts before she is beside the listener, from her speed.
- **A sound for as long as something lasts is longer than its longest, and let go** (0.1 s, its end's own blow over it). Over a hollow of a few frames it is not out: two frames off the floor played the end and began it again.
- **What grows over a fight is numbered files for its marks** (each thread, each egg, counted from the last so the last is always the biggest) and Volume for the rest (0.76 to 1 over five passes).
- **Count what A and B share before the page**: built on one core they were 0.6 to 0.75 alike and 1 to 1.5 dB apart in colour, which is one idea twice. Two ideas are under 0.4 and over 2.
- **Everything together buries a crack**: the layers that swell in over its first 0.1 s go 4 to 6 dB down in C.
- **The one that was not C was a thing the boss already does**: the thread she shoots keeps the bone Queen's own shot in front (0.8 dB down) with the new one behind it (7 down). A move both bodies share is offered with today's inside it.

### The breaker's ray (`Review/Breaker/`, 11 moments, C for every one in one round, 15 files shipped 2026-12-24)

Rescue Bravo's machine opening a crystal: three charges and three strikes, the ray held between them, the burst.

- **A held ray is a loop driven by its own width** (`(Power / 7) ^ 0.55`, its pitch with it), so it whispers while it charges and is gone in each breath; what grows into a blow (a charge, the last swell) is a baked file over it.
- **A strike is two sounds at once, one at each end**: the machine's (hammer, ray) at its mouth and what the crystal takes 64 studs off, levelled together (-6.5 and -9).
- **Three of a kind that grow are three files, not a bag**: named by their number, so the first is never heard third.
- **A charge is judged by its brightness as well as its level**: measure the pitch centre an eighth at a time. A loop bent up in speed as its level is drawn (`make_round1.climb`) climbs evenly, where a designed wind-up has bumps of its own.
- **A buried transient is not heard as weight**: the anvil and the breaking crystal were 10 to 13 dB under the boom until `checks.py` listed them.

### The Crystal Heart and the Egg Sac (`Review/VersionTricks/`, 17 moments, C for every one in one round, 31 files shipped 2026-12-24)

`Equipment/CrystalHeart` and `Equipment/EggSac`, in place of the bosses' own cues they had borrowed. The breaker's kit; what played was offered beside the new ones, and not one of it was kept.

- **What is heard often is levelled by how often, not by how good it is**: the first bake stood 3 to 5 dB over what played, which wins on a page and tires in a match. A crystal every two kills, a bite every half second and feet went 3 to 9 dB under a held gun.
- **A flight of any length ends on its blow**: one take whose END is the landing, its `TimePosition` moved on by what the flight is short of (`Haul`, `Run`), as a falling crystal is.
- **A small thing of a boss's has her voice, 4 to 9 semitones up**, over feet no other creature has.
- **Ten things let go 0.035 s apart are one take with ten cracks in it**, each higher; their arrivals, which the flights space, are a climb.
- **The game's own log times the page**: the films' stub of `SoundsCore` writes every cue with its second, so a version is heard exactly where the game plays it, on every film.

### HUSS, FLOSS, AURA and COPY ME (`Review/EmotesFour/`, 17 moments, C for every one in one round, one shout changed, 34 files shipped 2026-12-25)

- **A word nobody recorded is built from two mouths**: a man's quick breath and short effort for the "huh", a person's mouth-made snake hiss for the "ss", 0.07 s after. Nothing of the meme's own audio is in it.
- **Takes of one voice are held to one pitch**: "one of the huss voicelines is too acute" was a shout at 366 Hz among five at 185 to 260. Measure each take's own note (`hear_huss.py`, autocorrelation over its loudest 60 ms) before a bag is shown,
  and when one is called out, a page with every take alone and numbered finds it in one answer.
- **A flurry has takes of its own**, over before the next (0.11 s for punches 0.12 s apart): the normal ones would have lain on each other.
- **What lasts between two pulses is in the pulse's own tail** (AURA's +1000, 1.5 s long for one every 1.5 s): no loop to start and stop.

### The Crystal Giant and the eruption before him (`Review/CoreGiant/`, 50 moments, C for every one in one round, 73 files shipped 2026-12-28)
- **A page that begins with ONE whole film in each family** (72 s, "take one for everything") and folds the single sounds under it: fifty moments answered in one go. Three families: A rock, B lava, crystal and his voice, C both. C again.
- `Bosses.CrystalGiant.*` is him, `Deep.*` the eruption (the map's, so the later giants' ground uses it too). `TABLE.md` has each id, its clip's second and how long before its beat it starts.
- His voice is behind his blows, never over them; every wind-up ENDS on its blow after 0.03 to 0.1 s of nothing; what grows (five knocks, four bursts of light) is numbered sounds, not a bag.

### The three later giants, the ground and the tide (`Review/DeepGiants/`, 129 moments, C for every one in two rounds, 169 files shipped 2026-12-28)

- **One creature, deeper each time**: the same move is the same file, played lower (`PlaybackSpeed` 0.89 for the Molten Giant, 0.84 for the Shattered; The Core plays the Shattered's at 0.952), so a wind-up starts its length over its speed before the blow. Each has one thing of his own: light, stone held by lightning, a wheel of stone.
- `Bosses.MoltenGiant.*`, `Bosses.ShatteredGiant.*`, `Bosses.TheCore.*`, `Deep.*` (the stages and the tide). `TABLE.md` has each id, its clip's second, its build, and what stopped fitting when the fight changed after the page.
- **A fight still being changed is read again before its sounds ship**: five of 84 moments no longer matched what is seen.
  A round 2 on films of the code as it is that day mended them, from the picked version's own layers.
- **What lasts as long as the server says is a loop and an end** (`WakeBody`, `WakeStops`): one long take was too short once the hand could go on. What is baked past the loop's length is folded over its start, and the seam is measured on Roblox's own copy, downloaded back.

### Their films made again: keeping picked sounds on a move that changes (2026-12-29, 32 films approved; no sound made)

- **A picked sound stays; the beat that moved takes its cue with it.** Each maker lists which cue goes to which second and which new beats are silent (`Assets/effects/core/style/*/REPORT.md`): a silent beat is listed for a sound round, never filled on the way.
- **The new film's level is laid beside the old one's each half second**: the same within 1 dB but where a cue was meant to change. It finds a dropped or doubled cue in seconds, before anybody listens.
- **A landing with no sound of its own is lent the family's** (his last hand's slap is the Crystal Giant's `HandRests`), and the user is told that it is lent.
- Not heard by ear by anybody but the user, on the films.

### GOOBER's loaners (`Review/Loaner/`, all 14 picked, in the bank 2026-12-29, not heard in a match)

`Sounds.Events.Loaner.<Call, Fall, Slam, Burst, PowerUp, Held, Low, Dry, Throw, Return, Next, Leave>`. The weapon burns while it is held. Picked: Call C (round 1's,
whole), Fall A, Slam F, Burst D, PowerUp K (round 1's C, only the bubbles out), Low I, Dry J, Throw C, Return G, Next I, Leave I, and Held S: the Fireball's own file and line, at its level. `ship_picks.py` ships them, `film_shipped.py` films them off the bank, each held against its picked file.
The world's are `Min=60`, so whole for whoever they come to; `Call` and `Next` are `PlayOnRemove` (`PlayUINamed` plays a clip by taking it away). `LoanerController` fetches them (`warmAssets.Set`) the wave before one comes and again on its own.
GOOBER's five lines say only their first words: `UI/Radio/Voices` names one file for the whole line, whatever its number.

- **"Super underwhelming, just like tapping a box" is a small recording of an object** (round 2's click, catch and palm, 0.16 to 0.3 s): a moment that is small on screen still gets a whole sound, with a body and a tail. Before a page goes out, `checks3.py family` lays each cue beside what the game already
  plays for the same kind of thing (level, phone, how long it is heard) and names the weakest: mine is never it.
- **"We've made X before" is looked up before a new one is made** (`Sounds.txt`, then the reviews' recipes): an equip, a weapon ready, a thing going out. The shipped ones are offered as they are; the new one is made by the picked one's recipe.
- **A loop that "goes in and out" is different fires laid one after another**: lay them all at once, half a turn apart, then hold the level every 0.1 s (within 1 dB) and look at its pitch centre every 0.5 s too (a level that holds with a colour that jumps still goes in and out).
- **Something running out is one sound over its whole time**, not a tap a beat: a roar that chokes when the picture does and comes back weaker and lower, going straight into what ends it.
- **A layer called out by a word ("the power sound", "like bubbles"): show the layers with their numbers before taking anything out, and take out one.** G took out four where one was meant, and the shine they liked went with it (`Review/Loaner/inside.py` and `inside.js`: each recording alone as it is in the mix, or out of it, live; parts as flac, as mp3 they summed only 15 dB clean).
- **A power sound taken out leaves its blow short** (1.1 s to 0.5 heard): something else that is seen has to carry the length.
- **"The power sound, like bubbles" is a steady energy loop bent upward** (Gamemaster's `energy_force_spell_loop`): its level throbs 6 to 25 times a second as it climbs. `Review/Loaner/bubbles.py` scores it (4 to 5.3; the fires and blasts used here under 2; refuse over 2.6 on a layer.
  Separate hits a tenth of a second apart score high on the whole cue and are not it). A charge and a wind-up go the same way (not the recharge, `spell_recharge_poweup_02`: that was the shine they liked): a thing gets stronger here by what is seen (fire), not by a synth climbing.
- **"Underwhelming" next to a landing is its length and its floor before its level**: round 1's was 2.5 dB under `DrillLand`, but 16 dB down after 0.2 s where the pod's, the totem's and the drill's are 4 or 5 down, and over in 0.5 s where they last 1.1 to 1.4. `measure_bank.py <bank path>` prints a shipped cue's level, its phone level, how
  long it is heard and what is left 0.2, 0.5 and 0.9 s on: put a new blow beside its family's before showing it.
- **The best sound of a thing starts before its blow**: the file before it (`Burst`) carries the whole flight and ends 0.09 s short of the blow, so the show plays each on its own beat and the breath is still there on a slow frame.
- **One blow, for any weapon**: a rack and a lock after it were taken out. Nothing is seen to lock, and what is handed over may be a spatula or a book.
- **Levelled over what is held then**: the Laser Cannon held with its hits stands at -13.5, so a warning at -15 was 1 to 4 dB under it; it starts at -8.5 and sinks into the fight.
- **GOOBER's voice says syllables, not words**: a line with another number in it needs no take of its own when the number is as many syllables.

### The Slime class (`Review/SlimeClass/`, 35 moments, 171 files, C for every one, approved by the user in one round 2026-12-31)

`Abilities/{SlimeBall,BouncePad,GiantSlime}<Cue>` and `Cosmetics/SlimeHat/{Gulp,Squish}`. The page to change a pick is `round1/Slime_sounds_1.html`, the films with what is in the game `round1/video/`; a changed pick is a letter in `ship_picks.py`.
Three voices in every moment: jelly, rubber, everything. The library alone (its `Slime/`, `Rubber/`, `Balloon/`, `Foam/`, Gamemaster's wet punches, mud and water), nothing generated.

- **What multiplies is heard smaller by its own recordings**: the ball's four generations sit at 440, 1,180, 1,640 and 2,190 Hz (middle pitch), each from splats of that size, level going 3 dB down a step as the number doubles. No file is another one pitched.
- **A slap, a pull, a snap**: where a thing is seen drawn out for 0.13 s and let go, the pull swells under the slap and the snap lands on its frame, 4 to 5 dB under it, so it stays one sound.
- **A thing thrown higher each time grows by its length and its low end** (the pad's three flings: 0.25, 0.29, 0.34 s to 20 dB under, an octave lower), 1 dB at most by its level.
- **Takes are chosen out of many, not written one by one**: each layer has five to eight recordings, the layers turn against one another (`slime_kit.at`), and `chosen` keeps the ones 2 to 4 apart on alike.py's measure, none that sings, the leading recordings shared as little as can be.
- **A crowd of one cue is a patter by its gap**: `Cues.GAPS` (AbilityController) holds the least seconds between two of a name (a pop 0.045, a splat 0.07, a little one's hop 0.11) over SoundsCore's 35 ms merge. The streams (splats, catches, gulps, digests, the little ones) are on Crowd (`SoundsCore`'s `CROWD_ABILITIES`): ducked under the shots, on kept voices, inside a phone's cap.
- **A throb is drawn on the picture's own formula** (`slime_bake.throbbing`: the giant's swelling, sin(2 pi 3.5 s^2)), never by ear.
- The hat says only what no ability voices: a gulp on a run of kills, a press on a real fall (over 56 studs a second; a jump lands at 50).
- **Two uploads at once lost each other's ids**: `tools/sounds/upload.py` now adds each to `asset_ids.json` as it is by then, under a lock.
- When the PC is full, work split into one-thread parts (`slime_bake.py 2/6`) goes through the queue long before one job of eight.

### The Giant Hands (`Review/GiantHands/`, 37 files, all approved by Roblox; in the game 2027-01-01)

The user of the first round: "underwhelming for when it goes out and in, the actual clap is good". Kept from it (C): the clap's Meet, the heart, its beat, Full and Equip; the hand's coming and going (Crack, Rise, Fall, Shut, ClapRise, Sink) is set H, picked
among five. `ship_picks.py` holds the picks; why each is made so is in its `NOTES.md`.

### The Slime Blaster and the Dragon Claw (`Review/SlimeBlaster/`, 12 moments, 65 files, C; `Review/DragonClaw/`, 7 moments, 35 files, D; both approved by the user 2026-12-31, the Blaster's spit without its three cartoon squirts: made again, not heard yet)

`Sounds.Guns.SlimeBlaster.<Spit, Stick1 to 3, Swell, Pop, ChainPop, BossSwell, BossPop, Splat, Peek, Joy>` and `Sounds.Guns.DragonClaw.<Swipe, SwipeDown, Bite, Full, Palm, GiantFall, GiantRake>`. Pages: `round1/Slime_Blaster_sounds_1.html`, `round1/Dragon_Claw_sounds_2.html`; films with what is in the game in each `round1/video/`.

- **A thing that fills says how full it is by its middle pitch**: one, two, three blobs at about 300, 600 and 1,200 Hz. The takes are chosen towards that pitch (`blaster_bake.chosen`, `mid`), or the bags overlap and nothing climbs.
- **A chain is heard apart by where its energy is, not by its gap**: nearly all of a pop in its first 0.06 s, ten takes. `video.py` prints how far each stands over what rings before it (25 dB at a pop every 0.1 s).
- **A small creature's voice is a real small body's**: a pigeon's coo 7 to 9 semitones up, its end drawn up so that it asks, over the wet turn of the body. Never on what repeats: only as it looks at you and as it hops for joy.
- **A tear is three things one after another**, 0.024 s apart (real claws, and foam torn by something sharp), at the flame's own level: 7 dB under the swing they were not there at all.
- **A cue shorter than what is seen reads as a tap** (the palm 0.17 s, the burning hand 0.23): `tail=` on `blow` and a longer `hold`, never a louder peak.
- **Two makers can be given the same thing**: the claw was in the bank before its round began. Look in `Sounds.txt` first. A round that takes cues over from another takes them out of that one's `ship_picks.py` too, or its next `bank` puts the old ones back.
